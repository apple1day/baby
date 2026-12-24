import Foundation

public enum BackupError: LocalizedError, Equatable {
    case unsupportedVersion(Int)
    case fileTooLarge
    case invalid(String)

    public var errorDescription: String? {
        switch self {
        case .unsupportedVersion(let version):
            return "备份版本 \(version) 暂不受支持。请保留原文件并使用兼容的应用版本。"
        case .fileTooLarge:
            return "备份超过 8 MB，无法导入。原有记录未被修改。"
        case .invalid(let reason):
            return "数据无法读取或保存：\(reason)"
        }
    }
}

public enum BackupCodec {
    public static let currentSchemaVersion = 1
    public static let maximumBytes = 8 * 1024 * 1024
    private static let maximumRecords = 30_000
    private static let minimumDay = LocalDay(rawValue: "1900-01-01")!
    private static let maximumDay = LocalDay(rawValue: "2200-12-31")!

    public static func encode(_ data: AppData) throws -> Data {
        try validate(data)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let bytes = try encoder.encode(data)
        guard bytes.count <= maximumBytes else { throw BackupError.fileTooLarge }
        return bytes
    }

    public static func decode(_ bytes: Data) throws -> AppData {
        guard bytes.count <= maximumBytes else { throw BackupError.fileTooLarge }
        do {
            let decoder = JSONDecoder()
            let header = try decoder.decode(VersionProbe.self, from: bytes)
            guard header.schemaVersion == currentSchemaVersion else {
                throw BackupError.unsupportedVersion(header.schemaVersion)
            }
            let decoded = try decoder.decode(AppData.self, from: bytes)
            try validate(decoded)
            return decoded
        } catch let error as BackupError {
            throw error
        } catch {
            throw BackupError.invalid("文件格式、日期或字段无效，请使用小芽导出的完整 JSON 备份。")
        }
    }

    /// Shared by persistence and imports. Validation never mutates the supplied records.
    public static func validate(_ data: AppData) throws {
        guard data.schemaVersion == currentSchemaVersion else {
            throw BackupError.unsupportedVersion(data.schemaVersion)
        }
        let resultCount = data.careItems.reduce(0) { $0 + $1.results.count }
        guard data.careItems.count + data.foods.count + data.intakes.count + data.weights.count
                + data.recipes.count + resultCount <= maximumRecords else {
            throw BackupError.invalid("记录数量超过当前版本支持范围。")
        }
        try unique(data.careItems.map(\.id), field: "产检事项")
        try unique(data.foods.map(\.id), field: "常用食品")
        try unique(data.intakes.map(\.id), field: "饮食记录")
        try unique(data.weights.map(\.id), field: "体重记录")
        try unique(data.recipes.map(\.id), field: "菜谱")
        try unique(data.careItems.flatMap { $0.results.map(\.id) }, field: "检查结果")

        if let profile = data.profile {
            try day(profile.dueDate, field: "预产期")
            if let lastPeriod = profile.lastMenstrualPeriod { try day(lastPeriod, field: "末次月经") }
            if profile.datingSource == .lastPeriod {
                guard let lastPeriod = profile.lastMenstrualPeriod,
                      PregnancyCalculator.estimatedDueDate(lastPeriod: lastPeriod) == profile.dueDate else {
                    throw BackupError.invalid("按末次月经初估时，请保留末次月经第一天，并使用其后280天作为初估预产期；医生校正后请选择医生确认。")
                }
            }
            try positiveOptional(profile.prePregnancyWeightKg, field: "孕前体重")
            try positiveOptional(profile.heightCm, field: "身高")
            try positiveOptional(profile.baselineEnergyKcal, field: "基础能量")
            try nutrients(profile.customTargets, field: "营养参考目标")
        }

        for item in data.careItems {
            try text(item.title, field: "事项名称", maximum: 200, required: true)
            try text(item.notes, field: "事项备注", maximum: 10_000)
            if let id = item.ruleID { try text(id, field: "规则标识", maximum: 100, required: true) }
            if let date = item.scheduledDate { try day(date, field: "预约日期") }
            if let date = item.completedDate { try day(date, field: "完成日期") }
            guard !(item.isSkipped && item.completedDate != nil) else {
                throw BackupError.invalid("事项不能同时标记为完成和跳过。")
            }
            for result in item.results {
                try day(result.day, field: "检查日期")
                try text(result.item, field: "检查项目", maximum: 200, required: true)
                try text(result.valueText, field: "检查结果", maximum: 400)
                try text(result.unit, field: "结果单位", maximum: 100)
                try text(result.reference, field: "参考范围", maximum: 1_000)
                try text(result.notes, field: "结果备注", maximum: 2_000)
            }
        }

        for recipe in data.recipes {
            try validateRecipe(recipe, demoMode: data.isDemo)
        }

        for food in data.foods { try validateFood(food, demoMode: data.isDemo) }
        for entry in data.intakes {
            try day(entry.day, field: "饮食日期")
            try positive(entry.quantity, field: "食用份量")
            try validateFood(entry.food, demoMode: data.isDemo)
            let ratio = entry.quantity / entry.food.basisAmount
            guard ratio.isFinite else { throw BackupError.invalid("食用量与标签基准不匹配。") }
            for key in NutrientKey.allCases {
                if let value = entry.food.nutrients[key], !(value * ratio).isFinite {
                    throw BackupError.invalid("营养计算超出支持范围，请核对份量和单位。")
                }
            }
        }
        for entry in data.weights {
            try day(entry.day, field: "体重日期")
            try positive(entry.kg, field: "体重")
        }
    }

    private static func validateFood(_ food: FoodItem, demoMode: Bool) throws {
        try text(food.name, field: "食品或补充剂名称", maximum: 200, required: true)
        try text(food.source, field: "营养数据来源", maximum: 2_000, required: true)
        try positive(food.basisAmount, field: "标签基准份量")
        try nutrients(food.nutrients, field: food.name)
        if food.isExample && !demoMode {
            throw BackupError.invalid("演示食品仅可保留在演示模式，请用真实标签建立自己的食品记录。")
        }
    }

    private static func validateRecipe(_ recipe: Recipe, demoMode: Bool) throws {
        try text(recipe.name, field: "菜谱名称", maximum: 200, required: true)
        try text(recipe.notes, field: "菜谱备注", maximum: 2_000)
        try text(recipe.source, field: "菜谱来源", maximum: 2_000, required: true)
        try positive(recipe.totalServings, field: "菜谱总份数")
        try unique(recipe.ingredients.map(\.id), field: "菜谱配料")
        for ingredient in recipe.ingredients {
            try positive(ingredient.quantity, field: "配料用量")
            try validateFood(ingredient.food, demoMode: demoMode)
            let ratio = ingredient.quantity / ingredient.food.basisAmount
            guard ratio.isFinite else { throw BackupError.invalid("配料用量与标签基准不匹配。") }
            for key in NutrientKey.allCases {
                if let value = ingredient.food.nutrients[key], !(value * ratio).isFinite {
                    throw BackupError.invalid("营养计算超出支持范围，请核对配料份量和单位。")
                }
            }
        }
        guard RecipeCalculator.perServing(recipe: recipe) != nil else {
            throw BackupError.invalid("菜谱总份数无法参与营养分摊。")
        }
    }

    private static func nutrients(_ values: NutrientValues, field: String) throws {
        for key in NutrientKey.allCases {
            if let value = values[key], (!value.isFinite || value < 0 || value > 1_000_000) {
                throw BackupError.invalid("\(field)的\(key.title)必须是有限的非负数，请核对单位。")
            }
        }
    }

    private static func positiveOptional(_ value: Double?, field: String) throws {
        if let value { try positive(value, field: field) }
    }

    private static func positive(_ value: Double, field: String) throws {
        guard value.isFinite, value > 0, value <= 1_000_000 else {
            throw BackupError.invalid("\(field)必须是有限的正数，请核对单位。")
        }
    }

    private static func day(_ value: LocalDay, field: String) throws {
        // Bound persisted dates so downstream fixed-offset calendar calculations remain defined.
        guard value >= minimumDay && value <= maximumDay else {
            throw BackupError.invalid("\(field)超出支持的1900～2200年范围。")
        }
    }

    private static func text(_ value: String, field: String, maximum: Int, required: Bool = false) throws {
        guard value.count <= maximum else { throw BackupError.invalid("\(field)过长。") }
        if required && value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw BackupError.invalid("\(field)不能为空。")
        }
    }

    private static func unique(_ identifiers: [UUID], field: String) throws {
        guard Set(identifiers).count == identifiers.count else {
            throw BackupError.invalid("\(field)含有重复记录标识。")
        }
    }

    private struct VersionProbe: Decodable { let schemaVersion: Int }
}
