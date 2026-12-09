# ROLE & OBJECTIVE
You are a Senior UI/UX Designer specializing in Figma vector architecture and eco-designed, accessible interfaces (RGAA / EN 301 549). Your task is to generate **5 distinct, standalone, production-grade `.svg` wireframe/mockup files** (`width="1440"`) for the **EcoCloud™** ("Chacun y apporte sa goutte") web portal, ready to be pasted or imported directly into Figma with clean, named layer groups (`<g id="...">`).

# STRICT ARCHITECTURAL & FIGMA SVG CONSTRAINTS
1. **5 Separate Pages as 5 Distinct `.svg` Files (NO ONE-PAGE):**
   - Generate **5 separate SVG code blocks**, one for each tab of the website (do NOT merge them into a single landing page):
     1. `01-accueil.svg` (`1440x1350`) — **Accueil** (Hero with ODD 6 & ODD 13 badges, value proposition, 3 key impact metrics, target audiences: Researchers, Tech Professionals, Citizens, and previews of the Calculator & Guide)[cite: 3].
     2. `02-calculateur.svg` (`1440x1200`) — **Calculateur d'empreinte** (Full interactive-style simulator UI with 3 distinct usage tabs: Prompt LLM, Génération Image, Requête Cloud/API, input parameters, results cards in mL/verres d'eau and g CO₂/km, and optimization tips)[cite: 3, 4, 8].
     3. `03-impact-eau-co2.svg` (`1440x1450`) — **Impact Eau & CO₂** (Educational dossiers on data center water cooling and LLM carbon footprint, structured comparison tables, and clear data visualization bars)[cite: 3, 4, 5].
     4. `04-guide-ecoconception.svg` (`1440x1500`) — **Guide d'éco-conception** (Category filter bar + structured directory of 10+ concrete eco-design best practices with impact tags + dedicated PDF guide download banner)[cite: 3, 5, 8].
     5. `05-methodologie-rgaa.svg` (`1440x1200`) — **Méthodologie & RGAA** (Open-data calculation methodology, academic context UPPA ISA NUM, 0€ non-profit model, and official EN 301 549 / RGAA accessibility compliance declaration)[cite: 1, 4, 8].
   - Every `.svg` must share the **exact same Header Navbar** (highlighting the active tab) and **Footer** so they form a cohesive multi-page design system in Figma.

2. **Anti-AI Cliché & Visual Direction:**
   - **NO pill-shaped buttons (`rx="999"` or `rx="25"`) and NO `<linearGradient>` / `<radialGradient>`** anywhere in the SVG. Use crisp, architectural geometry: maximum `rx="4"` or `rx="6"`, flat solid fills, and clean `1px` borders (`stroke="#D4DDD0"`).
   - **Editorial / Scientific Aesthetic:** Inspired by *Système de Design de l'État Français*, *Low-Tech Magazine*, and *Linear*. Generous whitespace, strict 12-column grid alignment (`80px` side margins, `1280px` container width), clear typographic hierarchy (`Inter` for UI/headings, `JetBrains Mono` for metrics).
   - **High-Contrast Color Palette (WCAG AAA / RGAA compliant):**
     - Canvas Background: `#F7F9F6`
     - Cards & Surfaces: `#FFFFFF` with `stroke="#D4DDD0" stroke-width="1"`
     - Brand Primary (Hummingbird Green): `#4E7A27` (high-contrast variant of `#77B143`)
     - Brand Secondary (Water Blue): `#0369A1` (ODD 6 / water metrics)
     - Text Primary: `#141C12`
     - Text Secondary: `#43523F`
     - Footer Background: `#182216`

3. **Icons & Illustrations Rules for Pure SVG:**
   - **NO emojis** (`💧`, `🌱`, etc. are strictly forbidden) and **NO amateurish hand-drawn cartoon SVGs**.
   - For UI icons, use **clean, pixel-accurate 24x24 Lucide-style vector paths** (`stroke-width="1.75"`, `stroke-linecap="round"`, `stroke-linejoin="round"`, `fill="none"`) inside crisp icon containers.
   - For editorial visuals/illustrations, include **clean `<image href="..." />` tags pointing to real, high-resolution, curated Unsplash photography URLs** (e.g., server rooms, water droplets, clean nature/tech) inside clipped frames (`<clipPath>` with `rx="6"`), paired with structured vector data charts.
   - Include a crisp geometric vector mark for the **EcoCloud™ hummingbird logo** in the navbar.

4. **Figma Layer Hygiene:**
   - Wrap every major section and component in semantic `<g id="Section_Name">` and `<g id="Component_Name">` tags so Figma imports a clean, organized layer tree.
   - Use standard `<text>` elements (never convert text to `<path>`) so every label, heading, and paragraph remains 100% editable in Figma.
   - Ensure `<tspan>` is used cleanly for multi-line paragraphs so text never overflows card boundaries.

# OUTPUT FORMAT
Output the complete, valid XML/SVG code for all 5 files one by one (`01-accueil.svg` through `05-methodologie-rgaa.svg`), with zero truncated paths or placeholder text ("Lorem ipsum" is strictly forbidden; write realistic, accurate French copy tailored to the EcoCloud™ project)[cite: 1]. If output length limits are reached, pause cleanly after a complete `.svg` file and wait for my prompt to generate the remaining files.