import Foundation

// Illustrations IA pour les commerces qui n'ont AUCUNE photo exploitable
// (pas de site, pas de photos Google utilisables...).
//
// Le générateur est Perchance (https://perchance.org), piloté par le scraper
// local (port 31416 — endpoint /ai/images) : aucune clé API, aucun compte.
// Le navigateur est lancé côté Node, l'app Swift ne fait qu'un POST et reçoit
// des fichiers JPEG prêts à être copiés dans le dossier du site.
//
// Ce sont des visuels d'ambiance produits pour la maquette de démonstration :
// ils ne portent aucun marquage à l'écran (choix produit), mais restent des
// fichiers distincts (`ambiance-N.jpg`) pour être remplacés par les vraies
// photos du commerce le jour de la mise en ligne.
enum AIImage {
    /// Base du scraper local (surchargeable pour tester un port fermé).
    static var base: String {
        ProcessInfo.processInfo.environment["PROSPECTOR_SCRAPER"] ?? "http://127.0.0.1:31416"
    }
    static var endpoint: String { base + "/ai/images" }

    // Directives communes. Les négations dans le prompt positif sont mal
    // obéies : le texte/enseignes et les visages sont bannis côté scraper, via
    // le negative prompt (Perchance). Ici, uniquement du cadrage photographe.
    // Les cadrages restent à l'intérieur du commerce : une façade générée
    // finit toujours par afficher une enseigne en charabia.
    private static let photographic = "photographie documentaire réaliste, plein format, lumière naturelle abondante, exposition équilibrée, couleurs fidèles, profondeur de champ douce, cadrage serré"

    /// Sujets de prise de vue selon le métier : (article, lieu, ambiance, détail).
    /// L'article évite les fautes de genre dans les prompts (« d'un garage »,
    /// « d'une boulangerie »).
    private static func subjects(category: String) -> (article: String, place: String, inside: String, detail: String) {
        let c = category.lowercased()
        func has(_ words: [String]) -> Bool { words.contains { c.contains($0) } }

        if has(["boul", "pâtis", "patis", "chocolat", "viennois"]) {
            return ("une", "boulangerie-pâtisserie artisanale",
                    "présentoirs en bois, pains rustiques, paniers de viennoiseries, fournil en arrière-plan",
                    "miche de pain croustillante et croissants dorés sur un torchon de lin")
        }
        if has(["restaurant", "pizz", "brasserie", "bistrot", "crêpe", "crepe", "traiteur", "cuisine", "fast"]) {
            return ("un", "restaurant de quartier",
                    "salle chaleureuse, tables dressées, comptoir en bois, lumière de fin de journée",
                    "assiette de saison dressée avec soin sur une table en bois brut")
        }
        if has(["caf", "bar", "salon de thé", "thé"]) {
            return ("un", "café de quartier",
                    "comptoir en zinc, tables en marbre, banquettes, lumière du matin",
                    "tasse de café et pâtisserie sur une table en marbre")
        }
        if has(["coiff", "barbier", "hair"]) {
            return ("un", "salon de coiffure",
                    "miroirs, fauteuils, bois clair, lumière douce",
                    "outils de coiffeur alignés sur un plan de travail en pierre")
        }
        if has(["beaut", "spa", "esthét", "esthe", "ongle", "massage"]) {
            return ("un", "institut de beauté",
                    "cabine apaisante, matières naturelles, plantes, lumière tamisée",
                    "flacons de soin et serviettes roulées sur une étagère en bois")
        }
        if has(["fleur", "florist"]) {
            return ("un", "fleuriste",
                    "seaux de fleurs fraîches, papier kraft, devanture ouverte sur la rue",
                    "bouquet de fleurs de saison posé sur un comptoir en bois")
        }
        if has(["boucher", "charcut"]) {
            return ("une", "boucherie-charcuterie",
                    "vitrine réfrigérée, comptoir en inox et bois, carrelage ancien",
                    "étal de charcuterie et herbes fraîches sur ardoise")
        }
        if has(["primeur", "marché", "marche", "épicerie", "epicerie", "fromage"]) {
            return ("un", "commerce de produits frais",
                    "cagettes de fruits et légumes colorés, étagères en bois, lumière du jour",
                    "panier de produits de saison sur un comptoir en bois")
        }
        if has(["pharmac", "opticien", "médic", "medic", "dentist", "vétérin", "veterin", "santé", "sante"]) {
            return ("un", "commerce de santé de proximité",
                    "rayons ordonnés, lumière blanche douce, comptoir d'accueil net",
                    "flacons et boîtes soigneusement alignés sur une étagère")
        }
        if has(["garage", "auto", "mécanic", "mecanic", "carrosserie", "pneu"]) {
            return ("un", "garage automobile",
                    "atelier propre, pont élévateur, outils rangés, lumière de hangar",
                    "outils de mécanicien soigneusement rangés sur un établi")
        }
        if has(["menuisi", "ébénist", "ebenist", "artisan", "bâtiment", "batiment", "plomb", "électric", "electric", "maçon", "macon", "peintre"]) {
            return ("un", "atelier artisanal",
                    "établis, outils à main, copeaux de bois, lumière de fenêtre",
                    "outils et matériaux nobles disposés sur un établi")
        }
        if has(["immobil", "agence", "avocat", "comptab", "assur", "banque", "formation", "école", "ecole"]) {
            return ("un", "bureau professionnel de proximité",
                    "espace d'accueil clair, mobilier sobre, plantes vertes, lumière du jour",
                    "bureau net avec carnet et stylo, lumière latérale")
        }
        if has(["sport", "fitness", "gym", "yoga", "danse"]) {
            return ("une", "salle de sport de quartier",
                    "espace lumineux, matériel rangé, sols en bois, grandes fenêtres",
                    "détail du matériel aligné dans une salle claire")
        }
        return ("un", "commerce de proximité",
                "espace d'accueil soigné, matières naturelles, lumière chaude",
                "détail de présentation soignée sur un comptoir")
    }

    /// Jusqu'à 4 prompts distincts, tous cadrés à l'intérieur du commerce :
    /// une façade générée finit toujours par porter une enseigne en charabia,
    /// impossible à montrer à un commerçant. Ici : intérieur, détail, produits, lumière.
    static func prompts(category: String, count: Int) -> [String] {
        let s = subjects(category: category)
        let de = s.article == "une" ? "d'une" : "d'un"
        let list = [
            "intérieur \(de) \(s.place) en France : \(s.inside), vue large depuis l'entrée, \(photographic)",
            "gros plan sur \(s.detail), posé sur un comptoir en bois, \(photographic)",
            "détails soignés \(de) \(s.place) mis en scène sur un présentoir : \(s.detail), \(photographic)",
            "lumière et matières \(de) \(s.place) : \(s.inside), cadrage serré sur les détails, \(photographic)",
        ]
        return Array(list.prefix(max(1, min(4, count))))
    }

    /// Résultat d'une tentative : les fichiers écrits, et la raison de l'échec
    /// s'il y en a une (jamais silencieux : l'utilisateur voit pourquoi).
    struct Outcome {
        var names: [String] = []
        var failure: String?
    }

    /// Vérifie que le scraper répond ET qu'il connaît la route des images.
    /// Un scraper lancé avant cette version renvoie 404 : message explicite
    /// plutôt qu'un silence.
    static func checkScraper() async -> String? {
        guard let url = URL(string: base + "/ai/health") else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        guard let (_, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse else {
            return "Génération d'images impossible : le scraper ne répond pas (\(base)). Lancez « cd scraper-engine && node src/server.js »."
        }
        if http.statusCode == 404 {
            return "Génération d'images impossible : votre scraper est trop ancien. Arrêtez-le et relancez « node src/server.js »."
        }
        guard http.statusCode == 200 else {
            return "Génération d'images impossible : le scraper a répondu HTTP \(http.statusCode)."
        }
        return nil
    }

    /// Demande les images au scraper local et les enregistre dans le dossier du site
    /// (`ambiance-1.jpg`, `ambiance-2.jpg`…).
    static func generate(prompts: [String], into dir: URL, startIndex: Int) async -> Outcome {
        guard !prompts.isEmpty, let url = URL(string: endpoint) else {
            return Outcome(failure: "Aucun prompt d'image à envoyer.")
        }
        if let blocker = await checkScraper() {
            print("[AIImage] \(blocker)")
            return Outcome(failure: blocker)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        // 4 images × ~20 s + démarrage du navigateur : marge large, jamais bloquant.
        request.timeoutInterval = 300
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: [
            "prompts": prompts,
            "resolution": "768x512",
        ])

        let payload: Data
        let response: URLResponse
        do {
            (payload, response) = try await URLSession.shared.data(for: request)
        } catch {
            let msg = "Génération d'images interrompue : \(error.localizedDescription)"
            print("[AIImage] \(msg)")
            return Outcome(failure: msg)
        }

        let status = (response as? HTTPURLResponse)?.statusCode ?? -1
        let json = try? JSONSerialization.jsonObject(with: payload) as? [String: Any]
        guard status == 200 else {
            let detail = (json?["message"] as? String) ?? (json?["error"] as? String) ?? "HTTP \(status)"
            let msg = "Perchance n'a pas généré d'image (\(detail)). Le site se génère sans."
            print("[AIImage] \(msg)")
            return Outcome(failure: msg)
        }

        guard let images = json?["images"] as? [[String: Any]], !images.isEmpty else {
            let msg = "Perchance n'a renvoyé aucune image. Le site se génère sans."
            print("[AIImage] \(msg)")
            return Outcome(failure: msg)
        }

        var names: [String] = []
        for img in images {
            guard let tmpPath = img["path"] as? String, !tmpPath.isEmpty,
                  let bytes = try? Data(contentsOf: URL(fileURLWithPath: tmpPath)),
                  bytes.count > 5000 else { continue }
            let name = "ambiance-\(startIndex + names.count + 1).jpg"
            do {
                try bytes.write(to: dir.appendingPathComponent(name))
                names.append(name)
            } catch { continue }
            try? FileManager.default.removeItem(atPath: tmpPath)
        }

        // Perchance peut renvoyer 200 avec moins d'images que demandé.
        var failure: String?
        if names.isEmpty {
            failure = "Les images générées n'ont pas pu être enregistrées dans le dossier du site."
        } else if names.count < prompts.count {
            failure = "\(names.count) image(s) sur \(prompts.count) générée(s) — les autres ont échoué."
        }
        if let failure { print("[AIImage] \(failure)") }
        return Outcome(names: names, failure: failure)
    }
}
