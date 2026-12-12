'use client'

import { notFound } from 'next/navigation'
import { SignupScreen } from '@rhino-automotive-glass/auth-ui'
import { createClient } from '@/lib/supabase-browser'
import { SIGNUP_ENABLED } from '@/lib/auth/constants'

// Invite-only: /signup is not found while SIGNUP_ENABLED is false.
export default function SignupPage() {
  if (!SIGNUP_ENABLED) notFound()
  return <SignupScreen supabase={createClient()} />
}
