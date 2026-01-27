import { supabase } from '../lib/supabaseClient';
import { Database } from '../types/supabase-database';
import { RealtimeChannel } from '@supabase/supabase-js';

type TableName = keyof Database['public']['Tables'];
type Row<T extends TableName> = Database['public']['Tables'][T]['Row'];
type Insert<T extends TableName> = Database['public']['Tables'][T]['Insert'];
type Update<T extends TableName> = Database['public']['Tables'][T]['Update'];

export class BaseService<T extends TableName> {
    protected tableName: T;

    constructor(tableName: T) {
        this.tableName = tableName;
    }

    /**
     * Get the current user's company ID
     */
    protected async getCompanyId(): Promise<string | null> {
        const { data } = await supabase.auth.getSession();
        if (data.session?.user?.user_metadata?.company_id) {
            return data.session.user.user_metadata.company_id;
        }

        // Fallback to fetching profile if not in metadata
        if (data.session?.user) {
            const { data: profile } = await supabase
                .from('profiles')
                .select('company_id')
                .eq('id', data.session.user.id)
                .single();
            return profile?.company_id || null;
        }
        return null;
    }

    /**
     * Get all records (RLS automatically filters for the user)
     */
    async getAll() {
        const { data, error } = await supabase
            .from(this.tableName)
            .select('*')
            .order('created_at', { ascending: false });

        if (error) throw error;
        return data as Row<T>[];
    }

    /**
     * Get a single record by ID
     */
    async getById(id: string) {
        const { data, error } = await supabase
            .from(this.tableName)
            .select('*')
            .eq('id', id)
            .single();

        if (error) throw error;
        return data as Row<T>;
    }

    /**
     * Create a new record
     * Automatically attempts to inject company_id if missing
     */
    async create(data: Insert<T>) {
        const payload = { ...data } as any;

        // Auto-inject company_id if not present
        if (!payload.company_id) {
            const companyId = await this.getCompanyId();
            if (companyId) {
                payload.company_id = companyId;
            }
        }

        const { data: created, error } = await supabase
            .from(this.tableName)
            .insert(payload)
            .select()
            .single();

        if (error) throw error;
        return created as Row<T>;
    }

    /**
     * Update a record
     */
    async update(id: string, data: Update<T>) {
        const { data: updated, error } = await supabase
            .from(this.tableName)
            .update(data as any)
            .eq('id', id)
            .select()
            .single();

        if (error) throw error;
        return updated as Row<T>;
    }

    /**
     * Delete a record
     */
    async delete(id: string) {
        const { error } = await supabase
            .from(this.tableName)
            .delete()
            .eq('id', id);

        if (error) throw error;
        return true;
    }

    /**
     * Subscribe to Realtime changes
     */
    subscribe(
        callback: (payload: any) => void,
        event: 'INSERT' | 'UPDATE' | 'DELETE' | '*' = '*'
    ): RealtimeChannel {
        return supabase
            .channel(`public:${this.tableName}`)
            .on(
                'postgres_changes',
                { event, schema: 'public', table: this.tableName },
                (payload) => callback(payload)
            )
            .subscribe();
    }
}
