// Session refresh and auth page redirects come from the package
// (@rhino-automotive-glass/auth-ui/server); do not copy that logic back here.
// Only /admin needs sign-in: the catalog and /api stay public (API routes do
// their own role checks), and /auth/* and /reset-password stay open so email
// links work. Signed in, /reset-password opens only right after a recovery or
// invite link; other signed-in users go to /.
import { createAuthProxy } from '@rhino-automotive-glass/auth-ui/server'

export const proxy = createAuthProxy({
  supabaseUrl: process.env.NEXT_PUBLIC_SUPABASE_URL!,
  supabaseKey: process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!,
  isProtected: (path) => path.startsWith('/admin'),
})

export const config = {
  // Next.js reads this statically, so it stays in the app.
  // Static images excluded: the AuthLayout background must load signed out.
  matcher: [
    '/((?!_next/static|_next/image|favicon.ico|.*\\.(?:svg|png|jpg|jpeg|gif|webp|avif|ico)$).*)',
  ],
}
