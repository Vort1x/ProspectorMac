// Génération d'images IA via Perchance (https://perchance.org) — SANS clé API.
//
// Perchance n'expose pas d'API REST officielle : on pilote donc sa page
// « perchance-ai-api » dans un vrai Chrome (Playwright, fenêtre visible), on
// écoute la réponse interne `/api/generate` et on récupère les octets JPEG
// renvoyés par `downloadTemporaryImage*`. Aucune clé, aucun compte.
//
// Contraintes connues (2026) :
//  - Cloudflare bloque le mode headless → on lance un vrai Chrome headed ;
//  - les générations sont sérialisées côté Perchance → file d'attente locale ;
//  - les URL de téléchargement sont temporaires → on écrit tout de suite le
//    fichier sur disque et on renvoie son chemin.
//
// Si la page de vérification Cloudflare apparaît, on renvoie une erreur
// explicite (`cloudflare_blocked`) : l'appelant continue sans images IA.

import { chromium } from 'playwright';
import fs from 'fs';
import os from 'os';
import path from 'path';
import crypto from 'crypto';

const API_PAGE = 'https://perchance.org/perchance-ai-api';
const PAGE_TIMEOUT_MS = 120000;
const IDLE_CLOSE_MS = 3 * 60 * 1000;

// Les modèles d'image écrivent très mal : on bannit tout ce qui ressemble de
// près ou de loin à une enseigne, une affiche ou une inscription (le texte
// généré est du charabia, impossible à montrer à un commerçant).
const DEFAULT_NEGATIVE =
    'text, letters, words, writing, typography, sign, signage, shop sign, storefront sign, ' +
    'banner, poster, label, watermark, logo, signature, caption, gibberish, ' +
    'people, person, crowd, human face, portrait, deformed hands, extra fingers, ' +
    'cartoon, illustration, 3d render, oversaturated, nsfw';

const CHROME_ARGS = [
    '--no-sandbox',
    '--disable-setuid-sandbox',
    '--disable-blink-features=AutomationControlled',
    '--disable-infobars',
    '--no-first-run',
];

let context = null;
let contextMode = null;
let launching = null;
let queue = Promise.resolve();
let idleTimer = null;

// Profil persistant : conserve le cookie de clearance Cloudflare entre deux
// lancements, ce qui évite une revérification à chaque génération.
function profileDir() {
    if (process.env.PERCHANCE_PROFILE) return process.env.PERCHANCE_PROFILE;
    const base = process.platform === 'darwin'
        ? path.join(os.homedir(), 'Library', 'Application Support', 'ProspectorMac')
        : path.join(os.tmpdir(), 'prospector-mac');
    return path.join(base, 'perchance-profile');
}

async function launchPersistent(mode) {
    const options = {
        headless: false,
        viewport: { width: 1280, height: 900 },
        locale: 'fr-FR',
        args: CHROME_ARGS,
    };
    if (mode === 'chrome') options.channel = 'chrome';
    const ctx = await chromium.launchPersistentContext(profileDir(), options);
    await ctx.addInitScript(() => {
        Object.defineProperty(navigator, 'webdriver', { get: () => undefined });
    });
    return ctx;
}

async function ensureContext() {
    if (context) return context;
    if (launching) return launching;
    launching = (async () => {
        fs.mkdirSync(profileDir(), { recursive: true });
        // 1) vrai Chrome installé (le mieux noté par Cloudflare), 2) Chromium Playwright
        for (const mode of ['chrome', 'chromium']) {
            try {
                context = await launchPersistent(mode);
                contextMode = mode;
                return context;
            } catch (e) {
                if (mode === 'chromium') {
                    contextMode = null;
                    throw new Error('impossible de lancer Chrome/Chromium : ' + String(e.message || e).split('\n')[0]);
                }
            }
        }
        return context;
    })();
    try {
        return await launching;
    } finally {
        launching = null;
    }
}

function scheduleIdleClose() {
    if (idleTimer) clearTimeout(idleTimer);
    idleTimer = setTimeout(async () => {
        const ctx = context;
        context = null;
        contextMode = null;
        if (ctx) await ctx.close().catch(() => {});
    }, IDLE_CLOSE_MS);
    if (idleTimer.unref) idleTimer.unref();
}

// Une seule génération à la fois : Perchance refuse les requêtes parallèles
// (`waiting_for_prev_request_to_finish`).
function enqueue(task) {
    const run = queue.then(task, task);
    queue = run.catch(() => {});
    return run;
}

function looksBlocked(text) {
    const t = (text || '').toLowerCase();
    return t.includes('security verification') || t.includes('just a moment') || t.includes('vérification de sécurité');
}

async function generateOne(prompt, { resolution, negativePrompt, seed }) {
    const ctx = await ensureContext();
    const page = await ctx.newPage();
    let result = null;
    let imageBytes = null;
    let imageError = null;

    const onResponse = async (r) => {
        const u = r.url();
        try {
            if (u.includes('/api/generate')) {
                const json = await r.json();
                result = json;
            } else if (u.includes('downloadTemporaryImage') && !imageBytes) {
                const buf = await r.body();
                if (buf && buf.length > 2000) imageBytes = buf;
            }
        } catch (e) {
            imageError = String(e.message || e);
        }
    };
    page.on('response', onResponse);

    try {
        const params = new URLSearchParams({
            prompt,
            format: 'json',
            id: crypto.randomUUID(),
            resolution: resolution || '768x512',
            seed: String(Number.isFinite(seed) && seed >= 0 ? seed : -1),
        });
        const negative = negativePrompt === undefined ? DEFAULT_NEGATIVE : negativePrompt;
        if (negative) params.set('negativePrompt', negative);

        await page.goto(API_PAGE + '?' + params.toString(), {
            waitUntil: 'domcontentloaded',
            timeout: 90000,
        }).catch(() => {});

        const deadline = Date.now() + PAGE_TIMEOUT_MS;
        while (!imageBytes && Date.now() < deadline) {
            await page.waitForTimeout(1500);
            if (imageBytes) break;
            if (result && result.status && result.status !== 'success' && result.status !== 'waiting_for_prev_request_to_finish') {
                // Erreur définitive (invalid_key, client_update_required…)
                if (result.status !== 'waiting_for_prev_request_to_finish') break;
            }
            // Page bloquée par Cloudflare : inutile d'attendre 2 minutes
            const body = await page.evaluate(() => (document.body ? document.body.innerText.slice(0, 400) : ''))
                .catch(() => '');
            if (looksBlocked(body)) {
                const err = new Error('Cloudflare demande une vérification : ouvrez Chrome et validez-la une fois.');
                err.code = 'cloudflare_blocked';
                throw err;
            }
        }

        if (!imageBytes) {
            const status = result && result.status ? result.status : 'timeout';
            const err = new Error(
                result && result.status
                    ? `Perchance a répondu « ${status} »`
                    : `aucune image reçue (${status})`
            );
            err.code = status === 'waiting_for_prev_request_to_finish' ? 'busy' : 'no_image';
            if (imageError) err.message += ` — ${imageError}`;
            throw err;
        }

        const ext = result && result.fileExtension ? String(result.fileExtension).replace('jpeg', 'jpg') : 'jpg';
        const file = path.join(os.tmpdir(), `prospector-ia-${Date.now()}-${crypto.randomBytes(3).toString('hex')}.${ext}`);
        fs.writeFileSync(file, imageBytes);

        return {
            path: file,
            prompt,
            seed: result && Number.isFinite(result.seed) ? result.seed : null,
            width: (result && result.width) || 768,
            height: (result && result.height) || 512,
            bytes: imageBytes.length,
        };
    } finally {
        page.off('response', onResponse);
        await page.close().catch(() => {});
        scheduleIdleClose();
    }
}

async function generateOneWithRetry(prompt, options, attempts = 2) {
    let lastError = null;
    for (let i = 0; i < attempts; i++) {
        try {
            return await generateOne(prompt, options);
        } catch (e) {
            lastError = e;
            if (e.code === 'cloudflare_blocked') break;
            if (i < attempts - 1) await new Promise(r => setTimeout(r, 6000));
        }
    }
    throw lastError;
}

/**
 * Génère une image par prompt (max 4), séquentiellement.
 * @returns {Promise<{images: Array, errors: Array}>}
 */
export async function generateImages(prompts, options = {}) {
    const list = (Array.isArray(prompts) ? prompts : [])
        .map(p => String(p || '').trim())
        .filter(Boolean)
        .slice(0, 4);
    if (!list.length) throw new Error('prompts required');

    const images = [];
    const errors = [];
    for (const prompt of list) {
        try {
            images.push(await enqueue(() => generateOneWithRetry(prompt, options)));
        } catch (e) {
            errors.push({ prompt, error: String(e.message || e).split('\n')[0] });
            if (e.code === 'cloudflare_blocked') break;
        }
    }
    if (!images.length) {
        const err = new Error(errors[0] ? errors[0].error : 'aucune image générée');
        err.code = 'perchance_failed';
        err.details = errors;
        throw err;
    }
    return { images, errors };
}

export function status() {
    return {
        enabled: process.env.PERCHANCE_DISABLE !== '1',
        browser: context ? 'ready' : 'idle',
        mode: contextMode,
        profile: profileDir(),
    };
}

export async function shutdown() {
    if (idleTimer) clearTimeout(idleTimer);
    const ctx = context;
    context = null;
    contextMode = null;
    if (ctx) await ctx.close().catch(() => {});
}
