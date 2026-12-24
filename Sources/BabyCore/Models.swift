import Foundation

public enum DatingSource: String, Codable, CaseIterable, Identifiable, Sendable {
    case clinician, lastPeriod
    public var id: Self { self }
    public var title: String { self == .clinician ? "医生确认的预产期" : "按末次月经初估" }
}

public enum ReferencePlan: String, Codable, CaseIterable, Identifiable, Sendable {
    case mainlandSingleton, custom
    public var id: Self { self }
    public var title: String { self == .mainlandSingleton ? "中国大陆单胎参考" : "仅使用我的医嘱" }
}

public struct PregnancyProfile: Codable, Equatable, Sendable {
    public var dueDate: LocalDay
    public var datingSource: DatingSource
    public var lastMenstrualPeriod: LocalDay?
    public var referencePlan: ReferencePlan
    public var prePregnancyWeightKg: Double?
    public var heightCm: Double?
    public var baselineEnergyKcal: Double?
    public var customTargets: NutrientValues

    public init(dueDate: LocalDay, datingSource: DatingSource = .clinician,
                lastMenstrualPeriod: LocalDay? = nil,
                referencePlan: ReferencePlan = .mainlandSingleton,
                prePregnancyWeightKg: Double? = nil, heightCm: Double? = nil,
                baselineEnergyKcal: Double? = nil, customTargets: NutrientValues = NutrientValues()) {
        self.dueDate = dueDate
        self.datingSource = datingSource
        self.lastMenstrualPeriod = lastMenstrualPeriod
        self.referencePlan = referencePlan
        self.prePregnancyWeightKg = prePregnancyWeightKg
        self.heightCm = heightCm
        self.baselineEnergyKcal = baselineEnergyKcal
        self.customTargets = customTargets
    }
}

public enum NutrientKey: String, Codable, CaseIterable, Hashable, Identifiable, Sendable {
    case energyKcal, proteinG, carbohydratesG, fatG, fiberG, calciumMg, ironMg, folateDFEMcg
    public var id: Self { self }
    public var title: String {
        switch self {
        case .energyKcal: return "能量"
        case .proteinG: return "蛋白质"
        case .carbohydratesG: return "碳水化合物"
        case .fatG: return "脂肪"
        case .fiberG: return "膳食纤维"
        case .calciumMg: return "钙"
        case .ironMg: return "铁"
        case .folateDFEMcg: return "叶酸（DFE）"
        }
    }
    public var unit: String {
        switch self {
        case .energyKcal: return "千卡"
        case .proteinG, .carbohydratesG, .fatG, .fiberG: return "g"
        case .calciumMg, .ironMg: return "mg"
        case .folateDFEMcg: return "μg DFE"
        }
    }
}

/// nil means unrecorded/unknown; 0 means the label actually reports zero.
public struct NutrientValues: Codable, Equatable, Sendable {
    public var energyKcal: Double?
    public var proteinG: Double?
    public var carbohydratesG: Double?
    public var fatG: Double?
    public var fiberG: Double?
    public var calciumMg: Double?
    public var ironMg: Double?
    public var folateDFEMcg: Double?

    public init(energyKcal: Double? = nil, proteinG: Double? = nil,
                carbohydratesG: Double? = nil, fatG: Double? = nil,
                fiberG: Double? = nil, calciumMg: Double? = nil,
                ironMg: Double? = nil, folateDFEMcg: Double? = nil) {
        self.energyKcal = energyKcal
        self.proteinG = proteinG
        self.carbohydratesG = carbohydratesG
        self.fatG = fatG
        self.fiberG = fiberG
        self.calciumMg = calciumMg
        self.ironMg = ironMg
        self.folateDFEMcg = folateDFEMcg
    }

    public subscript(key: NutrientKey) -> Double? {
        get {
            switch key {
            case .energyKcal: return energyKcal
            case .proteinG: return proteinG
            case .carbohydratesG: return carbohydratesG
            case .fatG: return fatG
            case .fiberG: return fiberG
            case .calciumMg: return calciumMg
            case .ironMg: return ironMg
            case .folateDFEMcg: return folateDFEMcg
            }
        }
        set {
            switch key {
            case .energyKcal: energyKcal = newValue
            case .proteinG: proteinG = newValue
            case .carbohydratesG: carbohydratesG = newValue
            case .fatG: fatG = newValue
            case .fiberG: fiberG = newValue
            case .calciumMg: calciumMg = newValue
            case .ironMg: ironMg = newValue
            case .folateDFEMcg: folateDFEMcg = newValue
            }
        }
    }

    public func scaled(by factor: Double) -> NutrientValues {
        var result = NutrientValues()
        guard factor.isFinite, factor >= 0 else { return result }
        for key in NutrientKey.allCases {
            if let value = self[key], value.isFinite, value >= 0 {
                let scaled = value * factor
                if scaled.isFinite { result[key] = scaled }
            }
        }
        return result
    }
}

public enum IntakeKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case food, supplement
    public var id: Self { self }
    public var title: String { self == .food ? "食物" : "补充剂" }
}

public enum PortionUnit: String, Codable, CaseIterable, Identifiable, Sendable {
    case grams, milliliters, serving
    public var id: Self { self }
    public var title: String {
        switch self {
        case .grams: return "克（g）"
        case .milliliters: return "毫升（mL）"
        case .serving: return "份"
        }
    }
    public var symbol: String {
        switch self {
        case .grams: return "g"
        case .milliliters: return "mL"
        case .serving: return "份"
        }
    }
}

public enum Meal: String, Codable, CaseIterable, Identifiable, Sendable {
    case breakfast, lunch, dinner, snack
    public var id: Self { self }
    public var title: String {
        switch self {
        case .breakfast: return "早餐"
        case .lunch: return "午餐"
        case .dinner: return "晚餐"
        case .snack: return "加餐 / 其他"
        }
    }
}

public struct FoodItem: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var kind: IntakeKind
    public var unit: PortionUnit
    public var basisAmount: Double
    public var nutrients: NutrientValues
    public var source: String
    public var isExample: Bool

    public init(id: UUID = UUID(), name: String, kind: IntakeKind = .food,
                unit: PortionUnit = .grams, basisAmount: Double = 100,
                nutrients: NutrientValues = NutrientValues(), source: String = "手动录入",
                isExample: Bool = false) {
        self.id = id
        self.name = name
        self.kind = kind
        self.unit = unit
        self.basisAmount = basisAmount
        self.nutrients = nutrients
        self.source = source
        self.isExample = isExample
    }
}

public struct IntakeEntry: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var day: LocalDay
    public var meal: Meal
    public var food: FoodItem
    public var quantity: Double

    public init(id: UUID = UUID(), day: LocalDay, meal: Meal,
                food: FoodItem, quantity: Double) {
        self.id = id
        self.day = day
        self.meal = meal
        self.food = food
        self.quantity = quantity
    }

    public var nutrients: NutrientValues {
        guard food.basisAmount.isFinite, food.basisAmount > 0,
              quantity.isFinite, quantity > 0 else { return NutrientValues() }
        return food.nutrients.scaled(by: quantity / food.basisAmount)
    }
}

public struct WeightEntry: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var day: LocalDay
    public var kg: Double
    public init(id: UUID = UUID(), day: LocalDay, kg: Double) {
        self.id = id
        self.day = day
        self.kg = kg
    }
}

public struct MedicalSource: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var title: String
    public var organization: String
    public var url: String
    public var version: String
    public var summary: String
    public init(id: String, title: String, organization: String,
                url: String, version: String, summary: String) {
        self.id = id
        self.title = title
        self.organization = organization
        self.url = url
        self.version = version
        self.summary = summary
    }
}

public struct CareRule: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var title: String
    public var displayWindow: String
    public var earliestDay: Int?
    public var latestDay: Int?
    public var details: String
    public var sourceID: String
    public init(id: String, title: String, displayWindow: String,
                earliestDay: Int? = nil, latestDay: Int? = nil,
                details: String, sourceID: String) {
        self.id = id
        self.title = title
        self.displayWindow = displayWindow
        self.earliestDay = earliestDay
        self.latestDay = latestDay
        self.details = details
        self.sourceID = sourceID
    }
}

public struct CareItem: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var ruleID: String?
    public var title: String
    public var scheduledDate: LocalDay?
    public var completedDate: LocalDay?
    public var isSkipped: Bool
    public var notes: String
    public init(id: UUID = UUID(), ruleID: String? = nil, title: String,
                scheduledDate: LocalDay? = nil, completedDate: LocalDay? = nil,
                isSkipped: Bool = false, notes: String = "") {
        self.id = id
        self.ruleID = ruleID
        self.title = title
        self.scheduledDate = scheduledDate
        self.completedDate = completedDate
        self.isSkipped = isSkipped
        self.notes = notes
    }
}

public struct AppData: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var profile: PregnancyProfile?
    public var careItems: [CareItem]
    public var foods: [FoodItem]
    public var intakes: [IntakeEntry]
    public var weights: [WeightEntry]
    public var remindersEnabled: Bool
    public var isDemo: Bool

    public init(schemaVersion: Int = 1, profile: PregnancyProfile? = nil,
                careItems: [CareItem] = [], foods: [FoodItem] = [],
                intakes: [IntakeEntry] = [], weights: [WeightEntry] = [],
                remindersEnabled: Bool = false, isDemo: Bool = false) {
        self.schemaVersion = schemaVersion
        self.profile = profile
        self.careItems = careItems
        self.foods = foods
        self.intakes = intakes
        self.weights = weights
        self.remindersEnabled = remindersEnabled
        self.isDemo = isDemo
    }
}
