import Foundation

struct DeskDrug: Identifiable {
    let id: String
    let brand: String
    let group: String
    let use: String
    init(_ name: String, _ brand: String, _ group: String, _ use: String) {
        id = name
        self.brand = brand
        self.group = group
        self.use = use
    }

    static let catalog = [
        DeskDrug("Lisinopril", "Zestril", "ACE inhibitor", "High blood pressure"),
        DeskDrug("Enalapril", "Vasotec", "ACE inhibitor", "High blood pressure"),
        DeskDrug("Ramipril", "Altace", "ACE inhibitor", "High blood pressure"),
        DeskDrug("Benazepril", "Lotensin", "ACE inhibitor", "High blood pressure"),
        DeskDrug("Captopril", "Capoten", "ACE inhibitor", "High blood pressure"),
        DeskDrug("Losartan", "Cozaar", "Angiotensin receptor blocker", "High blood pressure"),
        DeskDrug("Valsartan", "Diovan", "Angiotensin receptor blocker", "High blood pressure"),
        DeskDrug("Irbesartan", "Avapro", "Angiotensin receptor blocker", "High blood pressure"),
        DeskDrug("Olmesartan", "Benicar", "Angiotensin receptor blocker", "High blood pressure"),
        DeskDrug("Telmisartan", "Micardis", "Angiotensin receptor blocker", "High blood pressure"),
        DeskDrug("Atenolol", "Tenormin", "Beta blocker", "High blood pressure"),
        DeskDrug("Metoprolol", "Lopressor", "Beta blocker", "High blood pressure"),
        DeskDrug("Carvedilol", "Coreg", "Beta blocker", "High blood pressure"),
        DeskDrug("Bisoprolol", "Zebeta", "Beta blocker", "High blood pressure"),
        DeskDrug("Nebivolol", "Bystolic", "Beta blocker", "High blood pressure"),
        DeskDrug("Amlodipine", "Norvasc", "Calcium channel blocker", "High blood pressure"),
        DeskDrug("Felodipine", "Plendil", "Calcium channel blocker", "High blood pressure"),
        DeskDrug("Atorvastatin", "Lipitor", "Statin", "High cholesterol"),
        DeskDrug("Rosuvastatin", "Crestor", "Statin", "High cholesterol"),
        DeskDrug("Simvastatin", "Zocor", "Statin", "High cholesterol"),
        DeskDrug("Pravastatin", "Pravachol", "Statin", "High cholesterol"),
        DeskDrug("Lovastatin", "Mevacor", "Statin", "High cholesterol"),
        DeskDrug("Pitavastatin", "Livalo", "Statin", "High cholesterol"),
        DeskDrug("Fluvastatin", "Lescol", "Statin", "High cholesterol"),
        DeskDrug("Metformin", "Glucophage", "Biguanide", "Type 2 diabetes"),
        DeskDrug("Glipizide", "Glucotrol", "Sulfonylurea", "Type 2 diabetes"),
        DeskDrug("Glimepiride", "Amaryl", "Sulfonylurea", "Type 2 diabetes"),
        DeskDrug("Glyburide", "Diabeta", "Sulfonylurea", "Type 2 diabetes"),
        DeskDrug("Empagliflozin", "Jardiance", "SGLT2 inhibitor", "Type 2 diabetes"),
        DeskDrug("Canagliflozin", "Invokana", "SGLT2 inhibitor", "Type 2 diabetes"),
        DeskDrug("Dapagliflozin", "Farxiga", "SGLT2 inhibitor", "Type 2 diabetes"),
        DeskDrug("Sitagliptin", "Januvia", "DPP-4 inhibitor", "Type 2 diabetes"),
        DeskDrug("Linagliptin", "Tradjenta", "DPP-4 inhibitor", "Type 2 diabetes"),
        DeskDrug("Saxagliptin", "Onglyza", "DPP-4 inhibitor", "Type 2 diabetes"),
        DeskDrug("Semaglutide", "Ozempic", "GLP-1 receptor agonist", "Type 2 diabetes"),
        DeskDrug("Dulaglutide", "Trulicity", "GLP-1 receptor agonist", "Type 2 diabetes"),
        DeskDrug("Liraglutide", "Victoza", "GLP-1 receptor agonist", "Type 2 diabetes"),
        DeskDrug("Omeprazole", "Prilosec", "Proton pump inhibitor", "Acid reflux (GERD)"),
        DeskDrug("Esomeprazole", "Nexium", "Proton pump inhibitor", "Acid reflux (GERD)"),
        DeskDrug("Pantoprazole", "Protonix", "Proton pump inhibitor", "Acid reflux (GERD)"),
        DeskDrug("Lansoprazole", "Prevacid", "Proton pump inhibitor", "Acid reflux (GERD)"),
        DeskDrug("Rabeprazole", "Aciphex", "Proton pump inhibitor", "Acid reflux (GERD)"),
        DeskDrug("Dexlansoprazole", "Dexilant", "Proton pump inhibitor", "Acid reflux (GERD)"),
        DeskDrug("Famotidine", "Pepcid", "H2 blocker", "Acid reflux (GERD)"),
        DeskDrug("Cimetidine", "Tagamet", "H2 blocker", "Acid reflux (GERD)"),
        DeskDrug("Fluoxetine", "Prozac", "SSRI", "Depression"),
        DeskDrug("Sertraline", "Zoloft", "SSRI", "Depression"),
        DeskDrug("Escitalopram", "Lexapro", "SSRI", "Depression"),
        DeskDrug("Citalopram", "Celexa", "SSRI", "Depression"),
        DeskDrug("Paroxetine", "Paxil", "SSRI", "Depression"),
        DeskDrug("Venlafaxine", "Effexor", "SNRI", "Depression"),
        DeskDrug("Duloxetine", "Cymbalta", "SNRI", "Depression"),
        DeskDrug("Desvenlafaxine", "Pristiq", "SNRI", "Depression"),
        DeskDrug("Cetirizine", "Zyrtec", "Antihistamine", "Allergy symptoms"),
        DeskDrug("Loratadine", "Claritin", "Antihistamine", "Allergy symptoms"),
        DeskDrug("Fexofenadine", "Allegra", "Antihistamine", "Allergy symptoms"),
        DeskDrug("Levocetirizine", "Xyzal", "Antihistamine", "Chronic idiopathic urticaria (hives)"),
        DeskDrug("Desloratadine", "Clarinex", "Antihistamine", "Allergy symptoms"),
        DeskDrug("Azithromycin", "Zithromax", "Macrolide antibiotic", "Selected bacterial infections"),
        DeskDrug("Clarithromycin", "Biaxin", "Macrolide antibiotic", "Selected bacterial infections"),
        DeskDrug("Erythromycin", "Ery-Tab", "Macrolide antibiotic", "Selected bacterial infections"),
        DeskDrug("Amoxicillin", "Amoxil", "Penicillin antibiotic", "Selected bacterial infections"),
        DeskDrug("Cephalexin", "Keflex", "Cephalosporin antibiotic", "Selected bacterial infections"),
        DeskDrug("Cefuroxime", "Ceftin", "Cephalosporin antibiotic", "Selected bacterial infections"),
        DeskDrug("Ceftriaxone", "Rocephin", "Cephalosporin antibiotic", "Selected bacterial infections"),
        DeskDrug("Cefixime", "Suprax", "Cephalosporin antibiotic", "Selected bacterial infections"),
        DeskDrug("Ciprofloxacin", "Cipro", "Fluoroquinolone antibiotic", "Selected bacterial infections"),
        DeskDrug("Levofloxacin", "Levaquin", "Fluoroquinolone antibiotic", "Selected bacterial infections"),
        DeskDrug("Moxifloxacin", "Avelox", "Fluoroquinolone antibiotic", "Selected bacterial infections"),
        DeskDrug("Ibuprofen", "Advil", "NSAID", "Arthritis pain"),
        DeskDrug("Naproxen", "Aleve", "NSAID", "Arthritis pain"),
        DeskDrug("Celecoxib", "Celebrex", "NSAID", "Arthritis pain"),
        DeskDrug("Meloxicam", "Mobic", "NSAID", "Arthritis pain"),
        DeskDrug("Diclofenac", "Voltaren", "NSAID", "Arthritis pain"),
        DeskDrug("Acetaminophen", "Tylenol", "Analgesic", "Pain and fever"),
        DeskDrug("Sumatriptan", "Imitrex", "Triptan", "Acute migraine"),
        DeskDrug("Rizatriptan", "Maxalt", "Triptan", "Acute migraine"),
        DeskDrug("Zolmitriptan", "Zomig", "Triptan", "Acute migraine"),
        DeskDrug("Eletriptan", "Relpax", "Triptan", "Acute migraine"),
        DeskDrug("Naratriptan", "Amerge", "Triptan", "Acute migraine"),
        DeskDrug("Levetiracetam", "Keppra", "Antiseizure medicine", "Certain seizure disorders"),
        DeskDrug("Lamotrigine", "Lamictal", "Antiseizure medicine", "Certain seizure disorders"),
        DeskDrug("Topiramate", "Topamax", "Antiseizure medicine", "Certain seizure disorders"),
        DeskDrug("Carbamazepine", "Tegretol", "Antiseizure medicine", "Certain seizure disorders"),
        DeskDrug("Phenytoin", "Dilantin", "Antiseizure medicine", "Certain seizure disorders"),
        DeskDrug("Gabapentin", "Neurontin", "Antiseizure medicine", "Certain seizure disorders"),
        DeskDrug("Levothyroxine", "Synthroid", "Thyroid hormone", "Hypothyroidism"),
        DeskDrug("Apixaban", "Eliquis", "Factor Xa inhibitor", "Treatment of deep vein thrombosis"),
        DeskDrug("Rivaroxaban", "Xarelto", "Factor Xa inhibitor", "Treatment of deep vein thrombosis"),
        DeskDrug("Albuterol", "Ventolin", "Short-acting beta agonist", "Bronchospasm"),
        DeskDrug("Levalbuterol", "Xopenex", "Short-acting beta agonist", "Bronchospasm"),
        DeskDrug("Acyclovir", "Zovirax", "Antiviral", "Shingles"),
        DeskDrug("Valacyclovir", "Valtrex", "Antiviral", "Shingles"),
        DeskDrug("Famciclovir", "Famvir", "Antiviral", "Shingles"),
        DeskDrug("Furosemide", "Lasix", "Loop diuretic", "Edema"),
        DeskDrug("Torsemide", "Demadex", "Loop diuretic", "Edema"),
        DeskDrug("Bumetanide", "Bumex", "Loop diuretic", "Edema"),
        DeskDrug("Alendronate", "Fosamax", "Bisphosphonate", "Osteoporosis"),
        DeskDrug("Risedronate", "Actonel", "Bisphosphonate", "Osteoporosis"),
        DeskDrug("Ibandronate", "Boniva", "Bisphosphonate", "Osteoporosis")
    ].sorted { $0.id < $1.id }

    static func search(_ input: String) -> [DeskDrug] {
        let key = input.trimmingCharacters(in: .whitespacesAndNewlines)
        return catalog.filter { key.isEmpty || [$0.id, $0.brand, $0.group, $0.use].contains { $0.localizedCaseInsensitiveContains(key) } }
    }
}

enum StudyMath: String, CaseIterable {
    case mass = "Mass", volume = "Volume", weight = "Weight"
    case mg = "From milligrams", mcg = "From micrograms", ml = "From milliliters", kg = "From kilograms"
    case labelVolume = "Liquid from label", gramsVolume = "Grams to liquid volume"
    case tablets = "Tablets", liquid = "Liquid or injection", weightDose = "Weight-based dose"
    case dilution = "After reconstitution", pump = "IV pump", drip = "Gravity drip", duration = "IV duration"
    var fields: [String] {
        switch self {
        case .mg: ["Milligrams"]
        case .mcg: ["Micrograms"]
        case .ml: ["Milliliters"]
        case .kg: ["Kilograms"]
        case .mass: ["Grams"]
        case .volume: ["Liters"]
        case .weight: ["Pounds"]
        case .labelVolume: ["Ordered mg", "Label mass in mg", "Label volume in mL"]
        case .gramsVolume: ["Ordered grams", "Label mass in mg", "Label volume in mL"]
        case .tablets: ["Ordered mg", "mg per tablet"]
        case .liquid: ["Ordered mg", "mg per mL"]
        case .weightDose: ["Ordered mg per kg per dose", "Weight in kg"]
        case .dilution: ["Total drug in mg", "Final volume in mL"]
        case .pump: ["Volume in mL", "Time in hours"]
        case .drip: ["Volume in mL", "Time in minutes", "Drops per mL"]
        case .duration: ["Volume in mL", "Rate in mL per hour"]
        }
    }

    func solve(_ input: [String]) -> String? {
        if Self.doseTopics.contains(self) {
            guard let steps = work(input) else { return nil }
            return steps.arithmetic + " " + steps.result
        }
        let values = input.prefix(fields.count).compactMap(Self.positive)
        guard values.count == fields.count else { return nil }
        let a = values[0]
        func result(_ value: Decimal, _ unit: String) -> String {
            var v = value, rounded = Decimal()
            NSDecimalRound(&rounded, &v, 6, .plain)
            if rounded == 0 { return "< 0.000001 " + unit }
            return (rounded == value ? "= " : "≈ ") + rounded.description + " " + unit
        }
        switch self {
        case .mg: return "\(a) mg ÷ 1000 " + result(a / 1000, "g") + "\n\(a) mg × 1000 " + result(a * 1000, "mcg")
        case .mcg: return "\(a) mcg ÷ 1000 " + result(a / 1000, "mg") + "\n\(a) mcg ÷ 1000000 " + result(a / 1000000, "g")
        case .ml: return "\(a) mL ÷ 1000 " + result(a / 1000, "L")
        case .kg: return "\(a) kg ÷ 0.45359237 " + result(a * 100000000 / 45359237, "lb")
        case .mass: return "\(a) g × 1000 " + result(a * 1000, "mg") + "\n× 1000 again " + result(a * 1000000, "mcg")
        case .volume: return "\(a) L × 1000 " + result(a * 1000, "mL")
        case .weight: return "\(a) lb × 0.45359237 " + result(a * 45359237 / 100000000, "kg")
        default: return nil
        }
    }
}
