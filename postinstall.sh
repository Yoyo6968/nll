#!/usr/bin/env bash
set -euo pipefail

mkdir -p public/images/deities
fetch_image() {
  local commons_file="$1"
  local output_file="$2"
  echo "Fetching full-resolution deity image: $output_file"
  curl -fLsS --retry 3 --retry-delay 2 --max-time 120 \
    -A 'NaamJapSeva/1.0 (https://naam-jap-seva.vercel.app)' \
    "https://commons.wikimedia.org/wiki/Special:FilePath/$commons_file" \
    -o "public/images/deities/$output_file"
  test -s "public/images/deities/$output_file"
  local bytes
  bytes="$(wc -c < "public/images/deities/$output_file")"
  if [ "$bytes" -lt 2048 ]; then
    echo "Image download looks incomplete: $output_file ($bytes bytes)" >&2
    exit 1
  fi
}

fetch_image 'Lord_Rama_with_arrows.jpg' 'ram.jpg'
fetch_image 'Krishna_lift_Govardhan_Hill.jpg' 'krishna.jpg'
fetch_image 'Hanuman_Deity.jpg' 'hanuman.jpg'
fetch_image 'Shiva_Painting.jpg' 'shiv.jpg'
fetch_image 'Ganesha_Painting.jpg' 'ganesh.jpg'
fetch_image 'Painting_of_Durga,_1820.jpg' 'durga.jpg'
fetch_image 'Lakshmi_on_her_lotus_in_the_water_with_Elephant_%28Chromolithograph%29%2C_by_Ravi_Varma.jpg' 'lakshmi.jpg'
fetch_image 'Vishnu_-_Hindu_Pantheon.jpg' 'vishnu.jpg'
fetch_image 'Saraswati.jpg' 'saraswati.jpg'
fetch_image 'Shirdi_Sai_Baba.jpg' 'sai.jpg'
fetch_image 'Four_headed_sun_god,_S%C5%ABrya.jpg' 'surya.jpg'
fetch_image 'Om.svg' 'om.svg'

cat > public/images/deities/ATTRIBUTION.md <<'CREDITS'
# Deity image credits

These are locally bundled at original Commons file resolution, replacing the previous 128x128 thumbnails.

- ram.jpg — https://commons.wikimedia.org/wiki/File:Lord_Rama_with_arrows.jpg — circa 1820, public-domain artwork.
- krishna.jpg — https://commons.wikimedia.org/wiki/File:Krishna_lift_Govardhan_Hill.jpg — CC BY-SA 4.0.
- hanuman.jpg — https://commons.wikimedia.org/wiki/File:Hanuman_Deity.jpg — CC0.
- shiv.jpg — https://commons.wikimedia.org/wiki/File:Shiva_Painting.jpg — public-domain artwork.
- ganesh.jpg — https://commons.wikimedia.org/wiki/File:Ganesha_Painting.jpg — CC BY-SA 4.0.
- durga.jpg — https://commons.wikimedia.org/wiki/File:Painting_of_Durga,_1820.jpg — British Museum source, CC BY-SA 4.0.
- lakshmi.jpg — https://commons.wikimedia.org/wiki/File:Lakshmi_on_her_lotus_in_the_water_with_Elephant_(Chromolithograph),_by_Ravi_Varma.jpg — Raja Ravi Varma, public domain.
- vishnu.jpg — https://commons.wikimedia.org/wiki/File:Vishnu_-_Hindu_Pantheon.jpg — public-domain artwork.
- saraswati.jpg — https://commons.wikimedia.org/wiki/File:Saraswati.jpg — Raja Ravi Varma, public domain.
- sai.jpg — https://commons.wikimedia.org/wiki/File:Shirdi_Sai_Baba.jpg — circa 1910, public domain.
- surya.jpg — https://commons.wikimedia.org/wiki/File:Four_headed_sun_god,_S%C5%ABrya.jpg — Company School, public domain artwork.
- om.svg — https://commons.wikimedia.org/wiki/File:Om.svg — Wikimedia Commons.

The Krishna, Ganesha, and Durga files are used under CC BY-SA 4.0. Their authorship and licence details are listed on their respective source pages. The remaining works are marked public domain or CC0 on Commons.
CREDITS

cat > lib/supabase/client.ts <<'CLIENT'
'use client';

import { createBrowserClient } from '@supabase/ssr';
import { getSiteUrl, getSupabaseEnv } from './config';

export function createSupabaseBrowserClient() {
  const { url, publishableKey, isConfigured } = getSupabaseEnv();
  if (!isConfigured) return null;
  return createBrowserClient(url, publishableKey);
}

export async function ensureAnonymousSession() {
  const supabase = createSupabaseBrowserClient();
  if (!supabase) return null;

  const { data: sessionData } = await supabase.auth.getSession();
  if (sessionData.session?.user) return sessionData.session.user;

  const { data, error } = await supabase.auth.signInAnonymously();
  if (error) return null;
  return data.user;
}

type BrowserSupabase = NonNullable<ReturnType<typeof createSupabaseBrowserClient>>;

async function getGuestClaimToken(supabase: BrowserSupabase): Promise<string | null> {
  try {
    const { data } = await supabase.auth.getUser();
    if (!data.user?.is_anonymous) return null;
    const response = await fetch('/api/guest/claim-token', { method: 'POST', cache: 'no-store' });
    if (!response.ok) return null;
    const payload = (await response.json()) as { claimToken?: string };
    return typeof payload.claimToken === 'string' ? payload.claimToken : null;
  } catch {
    return null;
  }
}

async function claimGuestCounts(supabase: BrowserSupabase, token: string | null) {
  if (!token) return;
  const { error } = await supabase.rpc('claim_guest_jap_counts', { p_claim_token: token });
  if (error) console.warn('Guest chant-count claim could not be completed:', error.message);
}

export async function signInWithEmailPassword(email: string, password: string) {
  const supabase = createSupabaseBrowserClient();
  if (!supabase) throw new Error('Supabase is not configured. Check the Vercel Supabase URL and public key settings.');
  const claimToken = await getGuestClaimToken(supabase);
  const { data, error } = await supabase.auth.signInWithPassword({ email: email.trim(), password });
  if (error) throw error;
  await claimGuestCounts(supabase, claimToken);
  return data;
}

export async function signUpWithEmailPassword(email: string, password: string) {
  const supabase = createSupabaseBrowserClient();
  if (!supabase) throw new Error('Supabase is not configured. Check the Vercel Supabase URL and public key settings.');
  const claimToken = await getGuestClaimToken(supabase);
  const callbackUrl = new URL('/auth/callback', getSiteUrl());
  callbackUrl.searchParams.set('next', '/dashboard');
  if (claimToken) callbackUrl.searchParams.set('claim_token', claimToken);
  const { data, error } = await supabase.auth.signUp({
    email: email.trim(),
    password,
    options: { emailRedirectTo: callbackUrl.toString() }
  });
  if (error) throw error;
  if (data.session) await claimGuestCounts(supabase, claimToken);
  return { data, emailConfirmationRequired: !data.session };
}
CLIENT

cat > components/AuthModal.tsx <<'AUTHMODAL'
'use client';

import React, { useState } from 'react';
import { ArrowRight, CheckCircle2, LoaderCircle, Lock, Mail, ShieldCheck, UserPlus, X } from 'lucide-react';
import { signInWithEmailPassword, signUpWithEmailPassword } from '@/lib/supabase/client';
import { useJapStore } from '@/lib/jap/store';

interface AuthModalProps {
  open: boolean;
  onClose: () => void;
}

type Status = { kind: 'success' | 'error'; message: string } | null;
type Mode = 'signin' | 'signup';

export function AuthModal({ open, onClose }: AuthModalProps) {
  const { lang } = useJapStore();
  const isHi = lang === 'hi';
  const [mode, setMode] = useState<Mode>('signin');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [status, setStatus] = useState<Status>(null);
  const [loading, setLoading] = useState(false);

  if (!open) return null;

  async function handleSubmit(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setStatus(null);
    const normalizedEmail = email.trim();
    if (!normalizedEmail || !password) {
      setStatus({ kind: 'error', message: isHi ? 'ईमेल और पासवर्ड दर्ज करें।' : 'Enter your email and password.' });
      return;
    }
    if (mode === 'signup' && password.length < 8) {
      setStatus({ kind: 'error', message: isHi ? 'पासवर्ड कम से कम 8 अक्षरों का होना चाहिए।' : 'Use a password with at least 8 characters.' });
      return;
    }

    setLoading(true);
    try {
      if (mode === 'signup') {
        const result = await signUpWithEmailPassword(normalizedEmail, password);
        if (result.emailConfirmationRequired) {
          setStatus({
            kind: 'success',
            message: isHi
              ? 'खाता बन गया है। अपना ईमेल खोलकर पुष्टि लिंक पर क्लिक करें, फिर लॉगिन करें।'
              : 'Account created. Check your email and confirm the address, then sign in.'
          });
        } else {
          window.location.assign('/dashboard');
        }
      } else {
        await signInWithEmailPassword(normalizedEmail, password);
        window.location.assign('/dashboard');
      }
    } catch (error) {
      setStatus({
        kind: 'error',
        message: error instanceof Error ? error.message : (isHi ? 'प्रमाणीकरण पूरा नहीं हो सका।' : 'Authentication could not be completed.')
      });
    } finally {
      setLoading(false);
    }
  }

  function changeMode(nextMode: Mode) {
    setMode(nextMode);
    setPassword('');
    setStatus(null);
  }

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center bg-stone-950/65 p-4 backdrop-blur-sm"
      role="presentation"
      onMouseDown={(event) => {
        if (event.target === event.currentTarget && !loading) onClose();
      }}
    >
      <section
        className="w-full max-w-md space-y-5 rounded-[1.75rem] border border-amber-200 bg-[#fffaf3] p-5 shadow-[0_30px_90px_rgba(0,0,0,.32)] sm:p-7 dark:border-amber-900 dark:bg-warmDarkCard"
        role="dialog"
        aria-modal="true"
        aria-labelledby="auth-modal-title"
      >
        <div className="flex items-start justify-between gap-4">
          <div>
            <span className="inline-flex items-center gap-2 rounded-full bg-amber-100 px-3 py-1 text-xs font-bold text-amber-900 dark:bg-amber-950 dark:text-amber-200">
              <ShieldCheck size={14} />
              {isHi ? 'सुरक्षित खाता' : 'Secure account'}
            </span>
            <h2 id="auth-modal-title" className="mt-3 text-xl font-extrabold tracking-tight text-deepRed dark:text-amber-300 sm:text-2xl">
              {mode === 'signup' ? (isHi ? 'नया खाता बनाएँ' : 'Create your account') : (isHi ? 'अपने जप को सुरक्षित रखें' : 'Save your chanting progress')}
            </h2>
          </div>
          <button
            type="button"
            onClick={onClose}
            disabled={loading}
            className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-amber-100 text-stone-700 transition hover:bg-amber-200 disabled:opacity-50 dark:bg-stone-800 dark:text-stone-100"
            aria-label={isHi ? 'बंद करें' : 'Close'}
          >
            <X size={19} />
          </button>
        </div>

        <p className="text-sm leading-6 text-stone-600 dark:text-stone-300">
          {isHi
            ? 'अपने ईमेल और पासवर्ड से लॉगिन करें। अतिथि जप गिनती उपलब्ध होने पर आपके खाते में जोड़ दी जाएगी।'
            : 'Sign in with your email and password. Guest chant counts on this device are transferred to your account when available.'}
        </p>

        <div className="grid grid-cols-2 gap-2 rounded-2xl bg-amber-100/70 p-1 dark:bg-stone-900">
          <button
            type="button"
            onClick={() => changeMode('signin')}
            disabled={loading}
            className={mode === 'signin'
              ? 'min-h-11 rounded-xl bg-white px-3 text-sm font-extrabold text-deepRed shadow-sm transition dark:bg-stone-700 dark:text-amber-200'
              : 'min-h-11 rounded-xl px-3 text-sm font-extrabold text-stone-600 transition dark:text-stone-300'}
          >
            {isHi ? 'लॉगिन' : 'Sign in'}
          </button>
          <button
            type="button"
            onClick={() => changeMode('signup')}
            disabled={loading}
            className={mode === 'signup'
              ? 'min-h-11 rounded-xl bg-white px-3 text-sm font-extrabold text-deepRed shadow-sm transition dark:bg-stone-700 dark:text-amber-200'
              : 'min-h-11 rounded-xl px-3 text-sm font-extrabold text-stone-600 transition dark:text-stone-300'}
          >
            {isHi ? 'खाता बनाएँ' : 'Create account'}
          </button>
        </div>

        <form onSubmit={handleSubmit} className="space-y-4">
          <label className="block space-y-2">
            <span className="text-sm font-bold text-stone-800 dark:text-stone-100">{isHi ? 'ईमेल' : 'Email address'}</span>
            <span className="flex items-center gap-3 rounded-xl border border-amber-900/20 bg-white px-4 dark:border-stone-700 dark:bg-stone-900">
              <Mail size={18} className="shrink-0 text-amber-700 dark:text-amber-300" />
              <input
                type="email"
                value={email}
                onChange={(event) => setEmail(event.target.value)}
                autoComplete="email"
                required
                placeholder="you@example.com"
                className="min-h-12 w-full bg-transparent text-sm text-stone-900 outline-none placeholder:text-stone-400 dark:text-white"
              />
            </span>
          </label>

          <label className="block space-y-2">
            <span className="text-sm font-bold text-stone-800 dark:text-stone-100">{isHi ? 'पासवर्ड' : 'Password'}</span>
            <span className="flex items-center gap-3 rounded-xl border border-amber-900/20 bg-white px-4 dark:border-stone-700 dark:bg-stone-900">
              <Lock size={18} className="shrink-0 text-amber-700 dark:text-amber-300" />
              <input
                type="password"
                value={password}
                onChange={(event) => setPassword(event.target.value)}
                autoComplete={mode === 'signup' ? 'new-password' : 'current-password'}
                minLength={mode === 'signup' ? 8 : 1}
                required
                placeholder={isHi ? 'पासवर्ड दर्ज करें' : 'Enter password'}
                className="min-h-12 w-full bg-transparent text-sm text-stone-900 outline-none placeholder:text-stone-400 dark:text-white"
              />
            </span>
            {mode === 'signup' && (
              <span className="block text-xs text-stone-500 dark:text-stone-400">
                {isHi ? 'कम से कम 8 अक्षर।' : 'At least 8 characters.'}
              </span>
            )}
          </label>

          {status && (
            <div
              role="status"
              aria-live="polite"
              className={status.kind === 'success'
                ? 'flex gap-2 rounded-xl bg-emerald-50 px-4 py-3 text-sm font-semibold text-emerald-800 dark:bg-emerald-950/50 dark:text-emerald-200'
                : 'flex gap-2 rounded-xl bg-red-50 px-4 py-3 text-sm font-semibold text-red-800 dark:bg-red-950/50 dark:text-red-200'}
            >
              {status.kind === 'success' ? <CheckCircle2 size={18} className="mt-0.5 shrink-0" /> : <ShieldCheck size={18} className="mt-0.5 shrink-0" />}
              <span>{status.message}</span>
            </div>
          )}

          <button
            type="submit"
            disabled={loading}
            className="flex min-h-14 w-full items-center justify-center gap-3 rounded-2xl bg-saffron px-5 py-3 text-base font-extrabold text-white shadow-sm transition hover:brightness-105 hover:shadow-md disabled:cursor-wait disabled:opacity-60"
          >
            {loading
              ? <LoaderCircle className="animate-spin" size={20} />
              : mode === 'signup'
                ? <UserPlus size={20} />
                : <ArrowRight size={20} />}
            {mode === 'signup' ? (isHi ? 'खाता बनाएँ' : 'Create account') : (isHi ? 'लॉगिन करें' : 'Sign in')}
          </button>
        </form>

        <p className="text-center text-xs leading-5 text-stone-500 dark:text-stone-400">
          {isHi
            ? 'ईमेल और पासवर्ड Supabase द्वारा सुरक्षित रखे जाते हैं।'
            : 'Your email and password are securely managed by Supabase.'}
        </p>
      </section>
    </div>
  );
}
AUTHMODAL

python3 - <<'PY'
from pathlib import Path
import re
p=Path('app/dashboard/page.tsx')
s=p.read_text()
s=s.replace(
 "import { createSupabaseBrowserClient, signInWithGoogle } from '@/lib/supabase/client';",
 "import { createSupabaseBrowserClient } from '@/lib/supabase/client';\nimport { AuthModal } from '@/components/AuthModal';"
)
s=s.replace(
 "  const [authError, setAuthError] = useState('');",
 "  const [authError, setAuthError] = useState('');\n  const [authOpen, setAuthOpen] = useState(false);"
)
s=s.replace(
 """      setAuthError(errorCode === 'provider_denied'
        ? (isHi ? 'Google लॉगिन रद्द किया गया। फिर से प्रयास करें।' : 'Google sign-in was cancelled or denied. Please try again.')
        : (isHi ? 'लॉगिन पूरा नहीं हो सका। Supabase में Google Provider और Redirect URL जाँचें।' : 'Sign-in could not be completed. Check the Google provider and redirect URL in Supabase.'));""",
 "      setAuthError(isHi ? 'लॉगिन पूरा नहीं हो सका। ईमेल और पासवर्ड जाँचें या नया खाता बनाएँ।' : 'Sign-in could not be completed. Check your email and password, or create an account.');"
)
s=s.replace("setUserEmail(data.user.email ?? 'Google Account');","setUserEmail(data.user.email ?? (isHi ? 'ईमेल खाता' : 'Email account'));")
google_handler = """  async function handleGoogleSignIn() {
    setAuthError('');
    try {
      await signInWithGoogle();
    } catch (error) {
      setAuthError(error instanceof Error ? error.message : 'Could not start Google sign-in.');
    }
  }

"""
s=s.replace(google_handler, "")
s=s.replace(
 """          <button
            type="button"
            onClick={() => void handleGoogleSignIn()}
            className="min-h-[52px] px-5 rounded-xl bg-saffron text-white font-extrabold"
          >
            🔐 {isHi ? 'Google से जुड़ें' : 'Continue with Google'}
          </button>""",
 """          <button
            type="button"
            onClick={() => setAuthOpen(true)}
            className="min-h-[52px] px-5 rounded-xl bg-saffron text-white font-extrabold"
          >
            🔐 {isHi ? 'ईमेल से लॉगिन / खाता बनाएँ' : 'Sign in / Create account'}
          </button>"""
)
if "AuthModal open={authOpen}" not in s:
    target="    </div>\n  );\n}"
    replacement="      <AuthModal open={authOpen} onClose={() => setAuthOpen(false)} />\n    </div>\n  );\n}"
    if target not in s:
        raise SystemExit('Could not insert dashboard AuthModal component')
    s=s.replace(target, replacement)
if 'signInWithGoogle' in s or 'Continue with Google' in s:
    raise SystemExit('A Google login reference remains in dashboard')
p.write_text(s)

p=Path('lib/supabase/config.ts')
s=p.read_text()
old_site_url = """export function getSiteUrl(): string {
  if (typeof window !== 'undefined' && window.location?.origin) {
    return window.location.origin;
  }
  return process.env.NEXT_PUBLIC_SITE_URL || 'http://localhost:3000';
}"""
new_site_url = """export function getSiteUrl(): string {
  // Use the configured canonical production URL before any local or preview origin.
  return process.env.NEXT_PUBLIC_SITE_URL
    || (typeof window !== 'undefined' && window.location?.origin)
    || 'http://localhost:3000';
}"""
if old_site_url in s:
    s = s.replace(old_site_url, new_site_url)
elif new_site_url not in s:
    raise SystemExit('Could not patch getSiteUrl safely')
p.write_text(s)

p=Path('lib/data/deities.ts')
s=p.read_text()
s=re.sub(
    r"image: 'https?://[^']*/images/deities/([a-z0-9_-]+)\.(?:webp|jpe?g|png|svg)',",
    lambda m: f"image: '/images/deities/{m.group(1)}.{ 'svg' if m.group(1) == 'om' else 'jpg' }',",
    s
)
local_count = len(re.findall(r"image: '/images/deities/", s))
if local_count != 12:
    raise SystemExit(f'Expected 12 local deity image paths after rewrite; found {local_count}')
p.write_text(s)

# Replace the last hard-coded image URLs in the landing hero and site header.
legacy_host = 'https://naam-jap-seva-7z06b5nor-aryanmakwanaa21-8255s-projects.vercel.app/images/deities/'
replacements = [
    (Path('app/page.tsx'), legacy_host + 'krishna.webp', '/images/deities/krishna.jpg'),
    (Path('components/AppShell.tsx'), legacy_host + 'om.webp', '/images/deities/om.svg'),
]
for path, old_url, local_url in replacements:
    source = path.read_text()
    if old_url in source:
        source = source.replace(old_url, local_url)
    if local_url not in source:
        raise SystemExit(f'Expected local image reference missing in {path}')
    path.write_text(source)

# Prevent another build from silently publishing legacy remote deity image URLs.
for root in (Path('app'), Path('components'), Path('lib')):
    for path in root.rglob('*'):
        if path.is_file() and path.suffix in ('.ts', '.tsx', '.js', '.jsx'):
            if legacy_host in path.read_text(errors='ignore'):
                raise SystemExit(f'Legacy deity image URL remains in {path}')
PY

if [ -f README.md ]; then
  if ! grep -q 'uses Supabase Email + Password authentication' README.md; then
    cat >> README.md <<'README_NOTE'

## Authentication

Naam Jap Seva uses Supabase Email + Password authentication. Google OAuth is not required.
New users create an account with an email address and password. When Supabase email confirmation
is enabled, the confirmation link returns to /auth/callback. The callback also completes the
single-use guest chant-count claim when a visitor upgrades from an anonymous session.
README_NOTE
  fi
fi

echo 'Post-install authentication and image patch complete.'
