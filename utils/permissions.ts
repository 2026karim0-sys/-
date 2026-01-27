/**
 * Permissions Utils - أدوات التحقق من الصلاحيات
 */

import { PermissionModule, PERMISSIONS, PermissionCode } from '../types/roles';

/**
 * التحقق من صلاحية معينة
 * 
 * @param userPermissions قائمة الصلاحيات المخصصة للمستخدم
 * @param rolePermissions قائمة صلاحيات الدور
 * @param requiredPermission الصلاحية المطلوبة
 */
export function hasPermission(
    userPermissions: string[],
    rolePermissions: string[],
    requiredPermission: string
): boolean {
    const allPermissions = [...rolePermissions, ...userPermissions];

    // التحقق من صلاحية كاملة
    if (allPermissions.includes('*')) return true;

    // التحقق من الصلاحية المطلوبة
    if (allPermissions.includes(requiredPermission)) return true;

    // التحقق من صلاحية الوحدة (module.*)
    const module = requiredPermission.split('.')[0];
    if (allPermissions.includes(`${module}.*`)) return true;

    return false;
}

/**
 * الحصول على قائمة الصلاحيات حسب الوحدة
 */
export function getPermissionsByModule(module: PermissionModule): PermissionCode[] {
    return Object.values(PERMISSIONS).filter(p => p.startsWith(`${module}.`));
}
