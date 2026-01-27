/**
 * Database Service - خدمة قاعدة البيانات
 * طبقة تجريد تدعم كلاً من LocalStorage و Supabase
 */

import { supabase, currentStorageMode } from '../lib/supabaseClient';
import { ActivityLogger } from './activityLogger';

// أنواع العمليات
type Operation = 'select' | 'insert' | 'update' | 'delete';

// واجهة النتيجة
interface DatabaseResult<T> {
    data: T | null;
    error: string | null;
}

// Helper to manage local storage
const LocalStorageHelper = {
    getTable: (table: string): any[] => {
        try {
            const data = localStorage.getItem(`db_${table}`);
            return data ? JSON.parse(data) : [];
        } catch (e) {
            console.error('Error reading from local storage:', e);
            return [];
        }
    },
    saveTable: (table: string, data: any[]) => {
        try {
            localStorage.setItem(`db_${table}`, JSON.stringify(data));
        } catch (e) {
            console.error('Error saving to local storage:', e);
        }
    }
};

/**
 * خدمة قاعدة البيانات
 */
export const DatabaseService = {
    /**
     * جلب البيانات
     */
    async select<T>(
        table: string,
        options?: {
            filter?: Record<string, unknown>;
            orderBy?: string;
            limit?: number;
        }
    ): Promise<DatabaseResult<T[]>> {
        // --- SUPABASE MODE ---
        if (currentStorageMode === 'supabase') {
            try {
                let query = supabase.from(table).select('*');

                if (options?.filter) {
                    Object.entries(options.filter).forEach(([key, value]) => {
                        query = query.eq(key, value);
                    });
                }

                if (options?.orderBy) {
                    const [column, direction] = options.orderBy.split(' ');
                    query = query.order(column, { ascending: direction !== 'desc' });
                }

                if (options?.limit) {
                    query = query.limit(options.limit);
                }

                const { data, error } = await query;
                if (error) throw error;
                return { data: data as T[], error: null };
            } catch (err: any) {
                console.error(`❌ Supabase select error (${table}):`, err);
                return { data: null, error: err.message };
            }
        }

        // --- LOCAL STORAGE MODE ---
        try {
            let data = LocalStorageHelper.getTable(table);

            if (options?.filter) {
                data = data.filter(item => {
                    return Object.entries(options.filter!).every(([key, value]) => item[key] == value);
                });
            }

            if (options?.orderBy) {
                const [column, direction] = options.orderBy.split(' ');
                data.sort((a, b) => {
                    if (a[column] < b[column]) return direction === 'desc' ? 1 : -1;
                    if (a[column] > b[column]) return direction === 'desc' ? -1 : 1;
                    return 0;
                });
            }

            if (options?.limit) {
                data = data.slice(0, options.limit);
            }

            return { data: data as T[], error: null };
        } catch (err) {
            const errorMessage = err instanceof Error ? err.message : String(err);
            console.error(`❌ Local select error (${table}):`, err);
            return { data: null, error: errorMessage };
        }
    },

    /**
     * إدراج البيانات
     */
    async insert<T extends { id?: string }>(
        table: string,
        data: T,
        context: { userId: string; branchId: string; userName?: string }
    ): Promise<DatabaseResult<T>> {
        // --- SUPABASE MODE ---
        if (currentStorageMode === 'supabase') {
            try {
                const { data: inserted, error } = await supabase
                    .from(table)
                    .insert(data as any)
                    .select()
                    .single();

                if (error) throw error;
                return { data: inserted as T, error: null };
            } catch (err: any) {
                console.error(`❌ Supabase insert error (${table}):`, err);
                return { data: null, error: err.message };
            }
        }

        // --- LOCAL STORAGE MODE ---
        try {
            const tableData = LocalStorageHelper.getTable(table);

            // إضافة معرف إذا لم يكن موجوداً
            const newData = {
                ...data,
                id: data.id || `${Date.now()}_${Math.random().toString(36).substr(2, 9)}`,
                created_at: new Date().toISOString(),
                updated_at: new Date().toISOString(),
                branch_id: context.branchId
            };

            tableData.push(newData);
            LocalStorageHelper.saveTable(table, tableData);

            // تسجيل النشاط (اختياري محلياً)
            ActivityLogger.log({
                action: 'create',
                entityType: table as any,
                entityId: newData.id,
                userId: context.userId,
                userName: context.userName || 'مستخدم',
                companyId: 'default',
                branchId: context.branchId,
                newData: newData as any
            });

            return { data: newData as T, error: null };
        } catch (err) {
            const errorMessage = err instanceof Error ? err.message : String(err);
            return { data: null, error: errorMessage };
        }
    },

    /**
     * تحديث البيانات
     */
    async update<T extends { id: string }>(
        table: string,
        id: string,
        updates: Partial<T>,
        context: { userId: string; branchId: string; userName?: string }
    ): Promise<DatabaseResult<T>> {
        // --- SUPABASE MODE ---
        if (currentStorageMode === 'supabase') {
            try {
                const { data: updated, error } = await supabase
                    .from(table)
                    .update(updates as any)
                    .eq('id', id)
                    .select()
                    .single();

                if (error) throw error;
                return { data: updated as T, error: null };
            } catch (err: any) {
                console.error(`❌ Supabase update error (${table}):`, err);
                return { data: null, error: err.message };
            }
        }

        // --- LOCAL STORAGE MODE ---
        try {
            const tableData = LocalStorageHelper.getTable(table);
            const index = tableData.findIndex(item => item.id === id);

            if (index === -1) {
                return { data: null, error: 'Record not found' };
            }

            const oldData = tableData[index];
            const updatedData = {
                ...oldData,
                ...updates,
                updated_at: new Date().toISOString()
            };

            tableData[index] = updatedData;
            LocalStorageHelper.saveTable(table, tableData);

            return { data: updatedData as T, error: null };
        } catch (err) {
            const errorMessage = err instanceof Error ? err.message : String(err);
            return { data: null, error: errorMessage };
        }
    },

    /**
     * حذف البيانات
     */
    async delete(
        table: string,
        id: string,
        context: { userId: string; branchId: string; userName?: string }
    ): Promise<DatabaseResult<boolean>> {
        // --- SUPABASE MODE ---
        if (currentStorageMode === 'supabase') {
            try {
                const { error } = await supabase
                    .from(table)
                    .delete()
                    .eq('id', id);

                if (error) throw error;
                return { data: true, error: null };
            } catch (err: any) {
                console.error(`❌ Supabase delete error (${table}):`, err);
                return { data: false, error: err.message };
            }
        }

        // --- LOCAL STORAGE MODE ---
        try {
            let tableData = LocalStorageHelper.getTable(table);
            const oldData = tableData.find(item => item.id === id);

            if (!oldData) {
                return { data: false, error: 'Record not found' };
            }

            tableData = tableData.filter(item => item.id !== id);
            LocalStorageHelper.saveTable(table, tableData);

            return { data: true, error: null };
        } catch (err) {
            const errorMessage = err instanceof Error ? err.message : String(err);
            return { data: false, error: errorMessage };
        }
    },

    /**
     * جلب سجل واحد
     */
    async selectOne<T>(
        table: string,
        id: string
    ): Promise<DatabaseResult<T>> {
        if (currentStorageMode === 'supabase') {
            try {
                const { data, error } = await supabase
                    .from(table)
                    .select('*')
                    .eq('id', id)
                    .single();

                if (error) throw error;
                return { data: data as T, error: null };
            } catch (err: any) {
                return { data: null, error: err.message };
            }
        }

        try {
            const tableData = LocalStorageHelper.getTable(table);
            const item = tableData.find(row => row.id === id);
            if (!item) return { data: null, error: 'Record not found' };
            return { data: item as T, error: null };
        } catch (err) {
            const errorMessage = err instanceof Error ? err.message : String(err);
            return { data: null, error: errorMessage };
        }
    },

    /**
     * إدراج متعدد
     */
    async insertMany<T extends { id?: string }>(
        table: string,
        items: T[],
        context: { userId: string; branchId: string; userName?: string }
    ): Promise<DatabaseResult<T[]>> {
        if (currentStorageMode === 'supabase') {
            try {
                const { data, error } = await supabase
                    .from(table)
                    .insert(items as any)
                    .select();

                if (error) throw error;
                return { data: data as T[], error: null };
            } catch (err: any) {
                return { data: null, error: err.message };
            }
        }

        try {
            const tableData = LocalStorageHelper.getTable(table);
            const newItems = items.map(item => ({
                ...item,
                id: item.id || `${Date.now()}_${Math.random().toString(36).substr(2, 9)}`,
                created_at: new Date().toISOString(),
                updated_at: new Date().toISOString(),
                branch_id: context.branchId
            }));

            tableData.push(...newItems);
            LocalStorageHelper.saveTable(table, tableData);
            return { data: newItems as T[], error: null };
        } catch (err) {
            const errorMessage = err instanceof Error ? err.message : String(err);
            return { data: null, error: errorMessage };
        }
    }
};

