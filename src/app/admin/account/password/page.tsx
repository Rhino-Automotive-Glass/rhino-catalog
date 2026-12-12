'use client'

// Password change for signed-in users, from @rhino-automotive-glass/auth-ui.
// Under /admin, so the proxy already requires sign-in. The package forms are
// light-only, so the form sits on a white card in both themes.
import { ChangePasswordForm } from '@rhino-automotive-glass/auth-ui'
import { createClient } from '@/lib/supabase-browser'
import { MIN_PASSWORD_LENGTH } from '@/lib/auth/constants'

export default function ChangePasswordPage() {
  const supabase = createClient()

  return (
    // Spanish like the form; the app's <html lang> is en.
    <div lang="es" className="mx-auto max-w-sm space-y-6 rounded-xl border border-gray-200 bg-white p-6 shadow-sm">
      <h1 className="text-2xl font-bold text-slate-900">Cambiar contraseña</h1>
      <ChangePasswordForm
        supabase={supabase}
        minLength={MIN_PASSWORD_LENGTH}
        className="max-w-none"
      />
    </div>
  )
}
