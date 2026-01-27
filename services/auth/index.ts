/**
 * Auth Index - تصدير خدمات المصادقة
 */

// Helper functions (kept for compatibility)
export { mapAuthError, mapUserToAuthUser } from './authHelpers';

// Main Auth Service
export { authService, type Session, type AuthResult } from './authService';

// Re-export methods as standalone for compatibility if needed (optional, checking usage is better)
// export const getSession = authService.getSession;
// export const getCurrentUser = authService.getUser;
// export const onAuthStateChange = authService.onAuthStateChange;
export { setupAuthListener } from './authService';

// Profile management
export { authProfileService, ensureProfileExists, updateProfile } from './authProfileService';

// Permissions
export {
    authPermissionsService,
    hasPermission,
    hasAnyPermission,
    getUserRole,
    isAdmin,
    isManagerOrAbove
} from './authPermissionsService';
