import Foundation

public enum CareRuleCatalog {
    public static let sources: [MedicalSource] = [
        MedicalSource(
            id: "nhc-dating-weight-2022",
            title: "妊娠期妇女体重增长推荐值标准",
            organization: "国家卫生健康委员会",
            url: "https://www.nhc.gov.cn/fzs/c100048/202208/c1a0aec21a0f43ef9f10d3d0847f62c9/files/1733124671316_56516.pdf",
            version: "WS/T 801—2022",
            summary: "妊娠期按约280天计算；孕早期未达14周、中期14～27＋6周、晚期28周起。体重范围适用于中国妇女单胎自然妊娠；身高低于140cm、孕前体重高于125kg不适用，合并症需个体化评价。"
        ),
        MedicalSource(
            id: "nhc-screening-2025",
            title: "关于进一步加强产前筛查服务管理的通知",
            organization: "国家卫生健康委员会办公厅",
            url: "https://wjw.fujian.gov.cn/xxgk/fgwj/gjwj/202504/t20250425_6904696.htm",
            version: "国卫办妇幼发〔2025〕6号 · 2025-03-26",
            summary: "早孕期超声筛查（含NT）窗口11～13＋6周，中孕期系统超声窗口20～24＋6周；须在有资质机构进行，具体预约遵循医院安排。"
        ),
        MedicalSource(
            id: "beijing-prenatal-2024",
            title: "产检攻略：检查重点和注意事项",
            organization: "北京妇产医院 / 北京市卫生健康委员会",
            url: "https://wjw.beijing.gov.cn/bmfw_20143/jkzs/jksh/202401/t20240109_3530334.html",
            version: "2024-01-08",
            summary: "仅引用初诊评估、按风险选择遗传筛查方案、24～28周糖耐量筛查等常见节点。具体检查项目、频率及检查前准备以个人医嘱和医院说明为准。"
        ),
        MedicalSource(
            id: "cma-gbs-2021",
            title: "预防围产期B族链球菌病（中国）专家共识",
            organization: "中华医学会围产医学分会、妇产科学分会产科学组",
            url: "https://cspm.cma.org.cn/index/news?id=3133",
            version: "2021",
            summary: "中国共识推荐孕35～37周GBS筛查。既往新生儿GBS病史、孕期GBS菌尿等情况需要医生另行处理，不能仅按普通提醒决定后续治疗。"
        ),
        MedicalSource(
            id: "nhc-energy-2024",
            title: "体重管理指导原则（2024年版）",
            organization: "国家卫生健康委员会",
            url: "https://www.nhc.gov.cn/wjw/ylyjs/202412/b3d40e0141834897808ce6c9dce76a60/files/1736390749000_59785.pdf",
            version: "2024",
            summary: "本版本选择该文件的能量参考：孕早期保持孕前能量需要，孕中期增加300千卡/日，孕晚期增加450千卡/日。只有用户填写适宜的基础能量后才计算；医生给定的总目标优先。不是自动配餐或补充剂处方。"
        ),
        MedicalSource(
            id: "nih-folate-units",
            title: "Folate — Health Professional Fact Sheet",
            organization: "NIH Office of Dietary Supplements",
            url: "https://ods.od.nih.gov/factsheets/Folate-HealthProfessional/",
            version: "单位说明；2026-12-24核对",
            summary: "食物叶酸、合成叶酸和膳食叶酸当量（DFE）不同。本应用仅接受已确认的μg DFE数值，不自动将叶酸片剂量换算，也不提供补充剂剂量建议。"
        )
    ]

    public static let rules: [CareRule] = [
        CareRule(id: "first-visit", title: "初诊与孕期建档", displayWindow: "发现妊娠后尽早安排",
                 earliestDay: 0,
                 details: "确认孕周和预产期，建立孕期档案并进行基础风险评估。根据个人情况由医院安排化验和其他检查，不必等待固定孕周。",
                 sourceID: "beijing-prenatal-2024"),
        CareRule(id: "nt", title: "早孕期超声 · NT", displayWindow: "孕11周～13周＋6天",
                 earliestDay: 77, latestDay: 97,
                 details: "提前联系有资质的医院预约。此处是指南参考窗口，实际检查以医院评估和预约为准；若已经过窗口，请向医院确认下一步。",
                 sourceID: "nhc-screening-2025"),
        CareRule(id: "genetic-screening", title: "确认遗传筛查方案", displayWindow: "按选定方案和医嘱安排",
                 details: "与医生确认适合自己的血清学筛查、无创DNA或产前诊断路径。不同检查不能全部视为人人必做，时间窗口也随方案不同。",
                 sourceID: "beijing-prenatal-2024"),
        CareRule(id: "anatomy", title: "中孕期系统超声", displayWindow: "孕20周～24周＋6天",
                 earliestDay: 140, latestDay: 174,
                 details: "通常称为系统排畸超声。请提前预约，医院可能安排更窄的适宜窗口。检查结果需由专业人员解读。",
                 sourceID: "nhc-screening-2025"),
        CareRule(id: "ogtt", title: "妊娠期糖尿病筛查", displayWindow: "孕24～28周 · 具体截止日按医院",
                 earliestDay: 168,
                 details: "常见检查为75g口服葡萄糖耐量试验（OGTT）。已有糖尿病或其他特殊情况由医生另排；检查前准备以医院说明为准。本规则不将原文未精确到天的窗口自动扩写。",
                 sourceID: "beijing-prenatal-2024"),
        CareRule(id: "late-followup", title: "孕晚期复查计划", displayWindow: "孕28周起按医院计划",
                 earliestDay: 196,
                 details: "确认后续复查频率、需要的生长评估及胎心监护等。每项具体检查由医生结合个人情况决定，可在这里填写下次预约，也可新增独立事项。",
                 sourceID: "beijing-prenatal-2024"),
        CareRule(id: "gbs", title: "GBS筛查", displayWindow: "孕35～37周 · 具体日期按医院",
                 earliestDay: 245,
                 details: "中国相关专家共识的常见筛查窗口。既往新生儿GBS病史、孕期GBS菌尿等需由医生另行处理；筛查结果不能直接用于自行用药。",
                 sourceID: "cma-gbs-2021"),
        CareRule(id: "birth-plan", title: "临近分娩的安排", displayWindow: "孕37周起按医嘱复查",
                 earliestDay: 259,
                 details: "核对后续产检、住院联系办法和分娩准备。临近或超过预产期的安排由医院决定，预产期本身不代表必须当天分娩。",
                 sourceID: "beijing-prenatal-2024")
    ]

    public static func rule(id: String?) -> CareRule? {
        guard let id else { return nil }
        return rules.first { $0.id == id }
    }

    public static func makeItems() -> [CareItem] {
        rules.map { CareItem(ruleID: $0.id, title: $0.title) }
    }
}
