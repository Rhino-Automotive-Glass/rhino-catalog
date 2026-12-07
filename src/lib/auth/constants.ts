// Rhino auth-ui app constants. Merge into the app's existing constants file;
// keep its other exports. Route classes, callback error messages and
// safeRedirectPath live in the package, not here.

/**
 * Self-signup switch. false: /signup 404s and the login page shows an
 * invitation notice instead of the signup link. Self-signed-up users get no
 * role; the app's authorization must deny them until an admin assigns one.
 */
export const SIGNUP_ENABLED = true

/**
 * Passed to SignupForm, UpdatePasswordForm and ChangePasswordForm (8, their
 * default). Imported by client pages; server code imports it from
 * '@rhino-automotive-glass/auth-ui/server' instead.
 */
export { MIN_PASSWORD_LENGTH } from '@rhino-automotive-glass/auth-ui'
