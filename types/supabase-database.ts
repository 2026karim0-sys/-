export type Json =
    | string
    | number
    | boolean
    | null
    | { [key: string]: Json | undefined }
    | Json[]

export interface Database {
    public: {
        Tables: {
            account_types: {
                Row: {
                    id: string
                    code: string
                    name_ar: string
                    name_en: string | null
                    nature: string | null // 'debit' | 'credit'
                    category: string | null // 'assets' | 'liabilities' | 'equity' | 'revenue' | 'expenses'
                    sort_order: number | null
                }
                Insert: {
                    id?: string
                    code: string
                    name_ar: string
                    name_en?: string | null
                    nature?: string | null
                    category?: string | null
                    sort_order?: number | null
                }
                Update: {
                    id?: string
                    code?: string
                    name_ar?: string
                    name_en?: string | null
                    nature?: string | null
                    category?: string | null
                    sort_order?: number | null
                }
                Relationships: []
            }
            accounts: {
                Row: {
                    id: string
                    company_id: string
                    account_type_id: string | null
                    parent_id: string | null
                    code: string
                    name_ar: string
                    name_en: string | null
                    description: string | null
                    current_balance: number | null
                    is_active: boolean | null
                    is_system: boolean | null
                    level: number | null
                    deleted_at: string | null
                    created_by: string | null
                    updated_by: string | null
                    created_at: string
                    updated_at: string
                    name: string | null
                }
                Insert: {
                    id?: string
                    company_id: string
                    account_type_id?: string | null
                    parent_id?: string | null
                    code: string
                    name_ar: string
                    name_en?: string | null
                    description?: string | null
                    current_balance?: number | null
                    is_active?: boolean | null
                    is_system?: boolean | null
                    level?: number | null
                    deleted_at?: string | null
                    created_by?: string | null
                    updated_by?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Update: {
                    id?: string
                    company_id?: string
                    account_type_id?: string | null
                    parent_id?: string | null
                    code?: string
                    name_ar?: string
                    name_en?: string | null
                    description?: string | null
                    current_balance?: number | null
                    is_active?: boolean | null
                    is_system?: boolean | null
                    level?: number | null
                    deleted_at?: string | null
                    created_by?: string | null
                    updated_by?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "accounts_account_type_id_fkey"
                        columns: ["account_type_id"]
                        isOneToOne: false
                        referencedRelation: "account_types"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "accounts_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "accounts_parent_id_fkey"
                        columns: ["parent_id"]
                        isOneToOne: false
                        referencedRelation: "accounts"
                        referencedColumns: ["id"]
                    }
                ]
            }
            categories: {
                Row: {
                    company_id: string
                    created_at: string
                    description: string | null
                    id: string
                    name: string
                    parent_id: string | null
                    is_active: boolean | null
                }
                Insert: {
                    company_id: string
                    created_at?: string
                    description?: string | null
                    id?: string
                    name: string
                    parent_id?: string | null
                    is_active?: boolean | null
                }
                Update: {
                    company_id?: string
                    created_at?: string
                    description?: string | null
                    id?: string
                    name?: string
                    parent_id?: string | null
                    is_active?: boolean | null
                }
                Relationships: [
                    {
                        foreignKeyName: "categories_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "categories_parent_id_fkey"
                        columns: ["parent_id"]
                        isOneToOne: false
                        referencedRelation: "categories"
                        referencedColumns: ["id"]
                    }
                ]
            }
            companies: {
                Row: {
                    id: string
                    name_ar: string
                    name_en: string | null
                    logo_url: string | null
                    tax_number: string | null
                    commercial_register: string | null
                    address: string | null
                    city: string | null
                    country: string | null // Default 'SA'
                    phone: string | null
                    email: string | null
                    website: string | null
                    default_currency: string | null // Default 'SAR'
                    fiscal_year_start: number | null // Default 1
                    settings: Json | null
                    is_active: boolean | null
                    deleted_at: string | null
                    created_by: string | null
                    created_at: string
                    updated_at: string
                    name: string | null
                }
                Insert: {
                    id?: string
                    name_ar: string
                    name_en?: string | null
                    logo_url?: string | null
                    tax_number?: string | null
                    commercial_register?: string | null
                    address?: string | null
                    city?: string | null
                    country?: string | null
                    phone?: string | null
                    email?: string | null
                    website?: string | null
                    default_currency?: string | null
                    fiscal_year_start?: number | null
                    settings?: Json | null
                    is_active?: boolean | null
                    deleted_at?: string | null
                    created_by?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Update: {
                    id?: string
                    name_ar?: string
                    name_en?: string | null
                    logo_url?: string | null
                    tax_number?: string | null
                    commercial_register?: string | null
                    address?: string | null
                    city?: string | null
                    country?: string | null
                    phone?: string | null
                    email?: string | null
                    website?: string | null
                    default_currency?: string | null
                    fiscal_year_start?: number | null
                    settings?: Json | null
                    is_active?: boolean | null
                    deleted_at?: string | null
                    created_by?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "companies_created_by_fkey"
                        columns: ["created_by"]
                        isOneToOne: false
                        referencedRelation: "profiles"
                        referencedColumns: ["id"]
                    }
                ]
            }
            currencies: {
                Row: {
                    id: string
                    company_id: string
                    code: string
                    name_ar: string
                    name_en: string | null
                    symbol: string | null
                    exchange_rate: number | null // Default 1
                    is_base: boolean | null
                    is_active: boolean | null
                    deleted_at: string | null
                    created_at: string
                    updated_at: string
                    name: string | null
                }
                Insert: {
                    id?: string
                    company_id: string
                    code: string
                    name_ar: string
                    name_en?: string | null
                    symbol?: string | null
                    exchange_rate?: number | null
                    is_base?: boolean | null
                    is_active?: boolean | null
                    deleted_at?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Update: {
                    id?: string
                    company_id?: string
                    code?: string
                    name_ar?: string
                    name_en?: string | null
                    symbol?: string | null
                    exchange_rate?: number | null
                    is_base?: boolean | null
                    is_active?: boolean | null
                    deleted_at?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "currencies_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    }
                ]
            }
            exchange_rates: {
                Row: {
                    company_id: string
                    created_at: string
                    created_by: string | null
                    date: string
                    from_currency: string
                    id: string
                    note: string | null
                    rate: number
                    to_currency: string
                }
                Insert: {
                    company_id: string
                    created_at?: string
                    created_by?: string | null
                    date: string
                    from_currency: string
                    id?: string
                    note?: string | null
                    rate: number
                    to_currency: string
                }
                Update: {
                    company_id?: string
                    created_at?: string
                    created_by?: string | null
                    date?: string
                    from_currency?: string
                    id?: string
                    note?: string | null
                    rate?: number
                    to_currency?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "exchange_rates_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "exchange_rates_created_by_fkey"
                        columns: ["created_by"]
                        isOneToOne: false
                        referencedRelation: "profiles"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "exchange_rates_from_currency_fkey"
                        columns: ["from_currency"]
                        isOneToOne: false
                        referencedRelation: "currencies"
                        referencedColumns: ["code"]
                    },
                    {
                        foreignKeyName: "exchange_rates_to_currency_fkey"
                        columns: ["to_currency"]
                        isOneToOne: false
                        referencedRelation: "currencies"
                        referencedColumns: ["code"]
                    }
                ]
            }
            fiscal_years: {
                Row: {
                    closed_at: string | null
                    closed_by: string | null
                    company_id: string
                    created_at: string
                    end_date: string
                    id: string
                    is_active: boolean | null
                    is_closed: boolean | null
                    name: string
                    start_date: string
                    updated_at: string
                }
                Insert: {
                    closed_at?: string | null
                    closed_by?: string | null
                    company_id: string
                    created_at?: string
                    end_date: string
                    id?: string
                    is_active?: boolean | null
                    is_closed?: boolean | null
                    name: string
                    start_date: string
                    updated_at?: string
                }
                Update: {
                    closed_at?: string | null
                    closed_by?: string | null
                    company_id?: string
                    created_at?: string
                    end_date?: string
                    id?: string
                    is_active?: boolean | null
                    is_closed?: boolean | null
                    name?: string
                    start_date?: string
                    updated_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "fiscal_years_closed_by_fkey"
                        columns: ["closed_by"]
                        isOneToOne: false
                        referencedRelation: "profiles"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "fiscal_years_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    }
                ]
            }
            journal_entries: {
                Row: {
                    id: string
                    company_id: string
                    fiscal_year_id: string | null
                    entry_number: string
                    entry_date: string
                    reference_type: string | null
                    reference_id: string | null
                    description: string | null
                    total_debit: number | null
                    total_credit: number | null
                    currency_code: string | null
                    status: string | null // 'draft' | 'posted' | 'cancelled'
                    is_auto: boolean | null
                    deleted_at: string | null
                    created_by: string | null
                    created_at: string
                    updated_at: string
                    project_id: string | null
                    cost_center_id: string | null
                }
                Insert: {
                    id?: string
                    company_id: string
                    fiscal_year_id?: string | null
                    entry_number: string
                    entry_date?: string
                    reference_type?: string | null
                    reference_id?: string | null
                    description?: string | null
                    total_debit?: number | null
                    total_credit?: number | null
                    currency_code?: string | null
                    status?: string | null
                    is_auto?: boolean | null
                    deleted_at?: string | null
                    created_by?: string | null
                    created_at?: string
                    updated_at?: string
                    project_id?: string | null
                    cost_center_id?: string | null
                }
                Update: {
                    id?: string
                    company_id?: string
                    fiscal_year_id?: string | null
                    entry_number?: string
                    entry_date?: string
                    reference_type?: string | null
                    reference_id?: string | null
                    description?: string | null
                    total_debit?: number | null
                    total_credit?: number | null
                    currency_code?: string | null
                    status?: string | null
                    is_auto?: boolean | null
                    deleted_at?: string | null
                    created_by?: string | null
                    created_at?: string
                    updated_at?: string
                    project_id?: string | null
                    cost_center_id?: string | null
                }
                Relationships: [
                    {
                        foreignKeyName: "journal_entries_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "journal_entries_fiscal_year_id_fkey"
                        columns: ["fiscal_year_id"]
                        isOneToOne: false
                        referencedRelation: "fiscal_years"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "journal_entries_created_by_fkey"
                        columns: ["created_by"]
                        isOneToOne: false
                        referencedRelation: "profiles"
                        referencedColumns: ["id"]
                    }
                ]
            }
            journal_entry_lines: {
                Row: {
                    id: string
                    journal_entry_id: string
                    account_id: string
                    partner_id: string | null
                    description: string | null
                    debit_amount: number | null
                    credit_amount: number | null
                    currency_code: string | null
                    exchange_rate: number | null
                    created_at: string
                    cost_center_id: string | null
                }
                Insert: {
                    id?: string
                    journal_entry_id: string
                    account_id: string
                    partner_id?: string | null
                    description?: string | null
                    debit_amount?: number | null
                    credit_amount?: number | null
                    currency_code?: string | null
                    exchange_rate?: number | null
                    created_at?: string
                    cost_center_id?: string | null
                }
                Update: {
                    id?: string
                    journal_entry_id?: string
                    account_id?: string
                    partner_id?: string | null
                    description?: string | null
                    debit_amount?: number | null
                    credit_amount?: number | null
                    currency_code?: string | null
                    exchange_rate?: number | null
                    created_at?: string
                    cost_center_id?: string | null
                }
                Relationships: [
                    {
                        foreignKeyName: "journal_entry_lines_journal_entry_id_fkey"
                        columns: ["journal_entry_id"]
                        isOneToOne: false
                        referencedRelation: "journal_entries"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "journal_entry_lines_account_id_fkey"
                        columns: ["account_id"]
                        isOneToOne: false
                        referencedRelation: "accounts"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "journal_entry_lines_partner_id_fkey"
                        columns: ["partner_id"]
                        isOneToOne: false
                        referencedRelation: "partners"
                        referencedColumns: ["id"]
                    }
                ]
            }

            products: {
                Row: {
                    id: string
                    company_id: string
                    category_id: string | null
                    unit_id: string | null
                    sku: string | null
                    barcode: string | null
                    name_ar: string
                    name_en: string | null
                    description: string | null
                    cost_price: number | null
                    sale_price: number | null
                    tax_rate: number | null
                    tax_code_id: string | null
                    current_stock: number | null
                    min_quantity: number | null
                    reorder_point: number | null
                    image_url: string | null
                    is_active: boolean | null
                    is_service: boolean | null
                    track_inventory: boolean | null
                    deleted_at: string | null
                    created_by: string | null
                    updated_by: string | null
                    created_at: string
                    updated_at: string
                    name: string | null
                    display_name: string | null
                }
                Insert: {
                    id?: string
                    company_id: string
                    category_id?: string | null
                    unit_id?: string | null
                    sku?: string | null
                    barcode?: string | null
                    name_ar: string
                    name_en?: string | null
                    description?: string | null
                    cost_price?: number | null
                    sale_price?: number | null
                    tax_rate?: number | null
                    tax_code_id?: string | null
                    current_stock?: number | null
                    min_quantity?: number | null
                    reorder_point?: number | null
                    image_url?: string | null
                    is_active?: boolean | null
                    is_service?: boolean | null
                    track_inventory?: boolean | null
                    deleted_at?: string | null
                    created_by?: string | null
                    updated_by?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Update: {
                    id?: string
                    company_id?: string
                    category_id?: string | null
                    unit_id?: string | null
                    sku?: string | null
                    barcode?: string | null
                    name_ar?: string
                    name_en?: string | null
                    description?: string | null
                    cost_price?: number | null
                    sale_price?: number | null
                    tax_rate?: number | null
                    tax_code_id?: string | null
                    current_stock?: number | null
                    min_quantity?: number | null
                    reorder_point?: number | null
                    image_url?: string | null
                    is_active?: boolean | null
                    is_service?: boolean | null
                    track_inventory?: boolean | null
                    deleted_at?: string | null
                    created_by?: string | null
                    updated_by?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "products_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "products_category_id_fkey"
                        columns: ["category_id"]
                        isOneToOne: false
                        referencedRelation: "categories"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "products_unit_id_fkey"
                        columns: ["unit_id"]
                        isOneToOne: false
                        referencedRelation: "units"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "products_tax_code_id_fkey"
                        columns: ["tax_code_id"]
                        isOneToOne: false
                        referencedRelation: "tax_codes"
                        referencedColumns: ["id"]
                    }
                ]
            }
            profiles: {
                Row: {
                    avatar_url: string | null
                    created_at: string
                    email: string | null
                    full_name: string | null
                    id: string
                    role: string | null
                    updated_at: string
                }
                Insert: {
                    avatar_url?: string | null
                    created_at?: string
                    email?: string | null
                    full_name?: string | null
                    id: string
                    role?: string | null
                    updated_at?: string
                }
                Update: {
                    avatar_url?: string | null
                    created_at?: string
                    email?: string | null
                    full_name?: string | null
                    id?: string
                    role?: string | null
                    updated_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "profiles_id_fkey"
                        columns: ["id"]
                        isOneToOne: true
                        referencedRelation: "users"
                        referencedColumns: ["id"]
                    }
                ]
            },
            partners: {
                Row: {
                    id: string
                    company_id: string
                    type: string // 'customer' | 'supplier' | 'both'
                    code: string | null
                    name_ar: string
                    name_en: string | null
                    tax_number: string | null
                    commercial_register: string | null
                    phone: string | null
                    email: string | null
                    address: string | null
                    city: string | null
                    country: string | null
                    credit_limit: number | null
                    current_balance: number | null
                    account_id: string | null
                    is_active: boolean | null
                    deleted_at: string | null
                    created_by: string | null
                    updated_by: string | null
                    created_at: string
                    updated_at: string
                    name: string | null
                    display_name: string | null
                }
                Insert: {
                    id?: string
                    company_id: string
                    type: string
                    code?: string | null
                    name_ar: string
                    name_en?: string | null
                    tax_number?: string | null
                    commercial_register?: string | null
                    phone?: string | null
                    email?: string | null
                    address?: string | null
                    city?: string | null
                    country?: string | null
                    credit_limit?: number | null
                    current_balance?: number | null
                    account_id?: string | null
                    is_active?: boolean | null
                    deleted_at?: string | null
                    created_by?: string | null
                    updated_by?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Update: {
                    id?: string
                    company_id?: string
                    type?: string
                    code?: string | null
                    name_ar?: string
                    name_en?: string | null
                    tax_number?: string | null
                    commercial_register?: string | null
                    phone?: string | null
                    email?: string | null
                    address?: string | null
                    city?: string | null
                    country?: string | null
                    credit_limit?: number | null
                    current_balance?: number | null
                    account_id?: string | null
                    is_active?: boolean | null
                    deleted_at?: string | null
                    created_by?: string | null
                    updated_by?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "partners_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "partners_account_id_fkey"
                        columns: ["account_id"]
                        isOneToOne: false
                        referencedRelation: "accounts"
                        referencedColumns: ["id"]
                    }
                ]
            },

            notifications: {
                Row: {
                    id: string
                    company_id: string
                    user_id: string | null
                    title: string
                    message: string | null
                    link: string | null
                    is_read: boolean | null
                    type: string | null
                    created_at: string
                }
                Insert: {
                    id?: string
                    company_id: string
                    user_id?: string | null
                    title: string
                    message?: string | null
                    link?: string | null
                    is_read?: boolean | null
                    type?: string | null
                    created_at?: string
                }
                Update: {
                    id?: string
                    company_id?: string
                    user_id?: string | null
                    title?: string
                    message?: string | null
                    link?: string | null
                    is_read?: boolean | null
                    type?: string | null
                    created_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "notifications_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "notifications_user_id_fkey"
                        columns: ["user_id"]
                        isOneToOne: false
                        referencedRelation: "profiles"
                        referencedColumns: ["id"]
                    }
                ]
            },

            branches: {
                Row: {
                    id: string
                    company_id: string
                    name: string
                    address: string | null
                    phone: string | null
                    is_main: boolean | null
                    is_active: boolean | null
                    created_at: string
                    updated_at: string
                }
                Insert: {
                    id?: string
                    company_id: string
                    name: string
                    address?: string | null
                    phone?: string | null
                    is_main?: boolean | null
                    is_active?: boolean | null
                    created_at?: string
                    updated_at?: string
                }
                Update: {
                    id?: string
                    company_id?: string
                    name?: string
                    address?: string | null
                    phone?: string | null
                    is_main?: boolean | null
                    is_active?: boolean | null
                    created_at?: string
                    updated_at?: string
                }
                Relationships: []
            },
            stock_movements: {
                Row: {
                    company_id: string
                    cost_price: number | null
                    created_at: string
                    created_by: string | null
                    id: string
                    movement_type: string
                    notes: string | null
                    product_id: string
                    quantity: number
                    reference_id: string | null
                    reference_type: string | null
                    warehouse_id: string
                }
                Insert: {
                    company_id: string
                    cost_price?: number | null
                    created_at?: string
                    created_by?: string | null
                    id?: string
                    movement_type: string
                    notes?: string | null
                    product_id: string
                    quantity: number
                    reference_id?: string | null
                    reference_type?: string | null
                    warehouse_id: string
                }
                Update: {
                    company_id?: string
                    cost_price?: number | null
                    created_at?: string
                    created_by?: string | null
                    id?: string
                    movement_type?: string
                    notes?: string | null
                    product_id?: string
                    quantity?: number
                    reference_id?: string | null
                    reference_type?: string | null
                    warehouse_id?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "stock_movements_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "stock_movements_created_by_fkey"
                        columns: ["created_by"]
                        isOneToOne: false
                        referencedRelation: "profiles"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "stock_movements_product_id_fkey"
                        columns: ["product_id"]
                        isOneToOne: false
                        referencedRelation: "products"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "stock_movements_warehouse_id_fkey"
                        columns: ["warehouse_id"]
                        isOneToOne: false
                        referencedRelation: "warehouses"
                        referencedColumns: ["id"]
                    }
                ]
            }
            user_companies: {
                Row: {
                    company_id: string
                    id: string
                    is_active: boolean | null
                    is_owner: boolean | null
                    joined_at: string
                    role: string | null
                    user_id: string
                }
                Insert: {
                    company_id: string
                    id?: string
                    is_active?: boolean | null
                    is_owner?: boolean | null
                    joined_at?: string
                    role?: string | null
                    user_id: string
                }
                Update: {
                    company_id?: string
                    id?: string
                    is_active?: boolean | null
                    is_owner?: boolean | null
                    joined_at?: string
                    role?: string | null
                    user_id?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "user_companies_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "user_companies_user_id_fkey"
                        columns: ["user_id"]
                        isOneToOne: false
                        referencedRelation: "profiles"
                        referencedColumns: ["id"]
                    }
                ]
            }
            warehouses: {
                Row: {
                    id: string
                    company_id: string
                    branch_id: string | null
                    code: string | null
                    name_ar: string
                    name_en: string | null
                    address: string | null
                    is_main: boolean | null
                    is_active: boolean | null
                    deleted_at: string | null
                    created_at: string
                    updated_at: string
                    name: string | null
                }
                Insert: {
                    id?: string
                    company_id: string
                    branch_id?: string | null
                    code?: string | null
                    name_ar: string
                    name_en?: string | null
                    address?: string | null
                    is_main?: boolean | null
                    is_active?: boolean | null
                    deleted_at?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Update: {
                    id?: string
                    company_id?: string
                    branch_id?: string | null
                    code?: string | null
                    name_ar?: string
                    name_en?: string | null
                    address?: string | null
                    is_main?: boolean | null
                    is_active?: boolean | null
                    deleted_at?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "warehouses_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "warehouses_branch_id_fkey"
                        columns: ["branch_id"]
                        isOneToOne: false
                        referencedRelation: "branches"
                        referencedColumns: ["id"]
                    }
                ]
            }
            units: {
                Row: {
                    id: string
                    company_id: string
                    name_ar: string
                    name_en: string
                    code: string | null
                    is_active: boolean
                    created_at: string
                }
                Insert: {
                    id?: string
                    company_id: string
                    name_ar: string
                    name_en: string
                    code?: string | null
                    is_active?: boolean
                    created_at?: string
                }
                Update: {
                    id?: string
                    company_id?: string
                    name_ar?: string
                    name_en?: string
                    code?: string | null
                    is_active?: boolean
                    created_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "units_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    }
                ]
            },
            sales: {
                Row: {
                    id: string
                    company_id: string
                    invoice_number: string
                    invoice_type: string | null
                    date: string
                    due_date: string | null
                    customer_id: string | null
                    warehouse_id: string | null
                    currency_code: string | null
                    exchange_rate: number | null
                    subtotal: number | null
                    tax_total: number | null
                    discount_total: number | null
                    shipping_cost: number | null
                    grand_total: number | null
                    paid_amount: number | null
                    remaining_amount: number | null
                    payment_method: string | null
                    status: string | null
                    notes: string | null
                    created_by: string | null
                    updated_by: string | null
                    created_at: string
                    updated_at: string
                }
                Insert: {
                    id?: string
                    company_id: string
                    invoice_number: string
                    invoice_type?: string | null
                    date?: string
                    due_date?: string | null
                    customer_id?: string | null
                    warehouse_id?: string | null
                    currency_code?: string | null
                    exchange_rate?: number | null
                    subtotal?: number | null
                    tax_total?: number | null
                    discount_total?: number | null
                    shipping_cost?: number | null
                    grand_total?: number | null
                    paid_amount?: number | null
                    // remaining_amount is GENERATED, do not insert
                    payment_method?: string | null
                    status?: string | null
                    notes?: string | null
                    created_by?: string | null
                    updated_by?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Update: {
                    id?: string
                    company_id?: string
                    invoice_number?: string
                    invoice_type?: string | null
                    date?: string
                    due_date?: string | null
                    customer_id?: string | null
                    warehouse_id?: string | null
                    currency_code?: string | null
                    exchange_rate?: number | null
                    subtotal?: number | null
                    tax_total?: number | null
                    discount_total?: number | null
                    shipping_cost?: number | null
                    grand_total?: number | null
                    paid_amount?: number | null
                    payment_method?: string | null
                    status?: string | null
                    notes?: string | null
                    created_by?: string | null
                    updated_by?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "sales_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "sales_customer_id_fkey"
                        columns: ["customer_id"]
                        isOneToOne: false
                        referencedRelation: "partners"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "sales_warehouse_id_fkey"
                        columns: ["warehouse_id"]
                        isOneToOne: false
                        referencedRelation: "warehouses"
                        referencedColumns: ["id"]
                    }
                ]
            },
            sale_items: {
                Row: {
                    id: string
                    sale_id: string
                    product_id: string | null
                    product_name: string
                    product_sku: string | null
                    quantity: number
                    unit_id: string | null
                    unit_price: number
                    subtotal_before_tax: number | null
                    discount_amount: number | null
                    tax_rate: number | null
                    tax_amount: number | null
                    total: number | null
                    created_at: string
                }
                Insert: {
                    id?: string
                    sale_id: string
                    product_id?: string | null
                    product_name: string
                    product_sku?: string | null
                    quantity: number
                    unit_id?: string | null
                    unit_price: number
                    // subtotal_before_tax GENERATED
                    discount_amount?: number | null
                    tax_rate?: number | null
                    // tax_amount GENERATED
                    // total GENERATED
                    created_at?: string
                }
                Update: {
                    id?: string
                    sale_id?: string
                    product_id?: string | null
                    product_name?: string
                    product_sku?: string | null
                    quantity?: number
                    unit_id?: string | null
                    unit_price?: number
                    discount_amount?: number | null
                    tax_rate?: number | null
                    created_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "sale_items_sale_id_fkey"
                        columns: ["sale_id"]
                        isOneToOne: false
                        referencedRelation: "sales"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "sale_items_product_id_fkey"
                        columns: ["product_id"]
                        isOneToOne: false
                        referencedRelation: "products"
                        referencedColumns: ["id"]
                    }
                ]
            },
            purchases: {
                Row: {
                    id: string
                    company_id: string
                    bill_number: string
                    date: string
                    due_date: string | null
                    supplier_id: string | null
                    warehouse_id: string | null
                    currency_code: string | null
                    exchange_rate: number | null
                    subtotal: number | null
                    tax_total: number | null
                    discount_total: number | null
                    shipping_cost: number | null
                    grand_total: number | null
                    paid_amount: number | null
                    payment_method: string | null
                    status: string | null
                    supplier_invoice_ref: string | null
                    notes: string | null
                    created_by: string | null
                    updated_by: string | null
                    created_at: string
                    updated_at: string
                }
                Insert: {
                    id?: string
                    company_id: string
                    bill_number: string
                    date?: string
                    due_date?: string | null
                    supplier_id?: string | null
                    warehouse_id?: string | null
                    currency_code?: string | null
                    exchange_rate?: number | null
                    subtotal?: number | null
                    tax_total?: number | null
                    discount_total?: number | null
                    shipping_cost?: number | null
                    grand_total?: number | null
                    paid_amount?: number | null
                    payment_method?: string | null
                    status?: string | null
                    supplier_invoice_ref?: string | null
                    notes?: string | null
                    created_by?: string | null
                    updated_by?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Update: {
                    id?: string
                    company_id?: string
                    bill_number?: string
                    date?: string
                    due_date?: string | null
                    supplier_id?: string | null
                    warehouse_id?: string | null
                    currency_code?: string | null
                    exchange_rate?: number | null
                    subtotal?: number | null
                    tax_total?: number | null
                    discount_total?: number | null
                    shipping_cost?: number | null
                    grand_total?: number | null
                    paid_amount?: number | null
                    payment_method?: string | null
                    status?: string | null
                    supplier_invoice_ref?: string | null
                    notes?: string | null
                    created_by?: string | null
                    updated_by?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "purchases_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "purchases_supplier_id_fkey"
                        columns: ["supplier_id"]
                        isOneToOne: false
                        referencedRelation: "partners"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "purchases_warehouse_id_fkey"
                        columns: ["warehouse_id"]
                        isOneToOne: false
                        referencedRelation: "warehouses"
                        referencedColumns: ["id"]
                    }
                ]
            },
            purchase_items: {
                Row: {
                    id: string
                    purchase_id: string
                    product_id: string | null
                    product_name: string
                    product_sku: string | null
                    quantity: number
                    unit_id: string | null
                    cost_price: number
                    discount_amount: number | null
                    tax_rate: number | null
                    tax_amount: number | null
                    total: number | null
                    created_at: string
                }
                Insert: {
                    id?: string
                    purchase_id: string
                    product_id?: string | null
                    product_name: string
                    product_sku?: string | null
                    quantity: number
                    unit_id?: string | null
                    cost_price: number
                    discount_amount?: number | null
                    tax_rate?: number | null
                    // tax_amount GENERATED
                    // total GENERATED
                    created_at?: string
                }
                Update: {
                    id?: string
                    purchase_id?: string
                    product_id?: string | null
                    product_name?: string
                    product_sku?: string | null
                    quantity?: number
                    unit_id?: string | null
                    cost_price?: number
                    discount_amount?: number | null
                    tax_rate?: number | null
                    created_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "purchase_items_purchase_id_fkey"
                        columns: ["purchase_id"]
                        isOneToOne: false
                        referencedRelation: "purchases"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "purchase_items_product_id_fkey"
                        columns: ["product_id"]
                        isOneToOne: false
                        referencedRelation: "products"
                        referencedColumns: ["id"]
                    }
                ]
            },
            vouchers: {
                Row: {
                    id: string
                    company_id: string
                    voucher_number: string
                    type: string
                    partner_id: string | null
                    account_id: string | null
                    amount: number
                    date: string
                    currency_code: string | null
                    exchange_rate: number | null
                    reference_type: string | null
                    reference_id: string | null
                    description: string | null
                    status: string | null
                    created_by: string | null
                    created_at: string
                }
                Insert: {
                    id?: string
                    company_id: string
                    voucher_number: string
                    type: string
                    partner_id?: string | null
                    account_id?: string | null
                    amount: number
                    date?: string
                    currency_code?: string | null
                    exchange_rate?: number | null
                    reference_type?: string | null
                    reference_id?: string | null
                    description?: string | null
                    status?: string | null
                    created_by?: string | null
                    created_at?: string
                }
                Update: {
                    id?: string
                    company_id?: string
                    voucher_number?: string
                    type?: string
                    partner_id?: string | null
                    account_id?: string | null
                    amount?: number
                    date?: string
                    currency_code?: string | null
                    exchange_rate?: number | null
                    reference_type?: string | null
                    reference_id?: string | null
                    description?: string | null
                    status?: string | null
                    created_by?: string | null
                    created_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "vouchers_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "vouchers_partner_id_fkey"
                        columns: ["partner_id"]
                        isOneToOne: false
                        referencedRelation: "partners"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "vouchers_account_id_fkey"
                        columns: ["account_id"]
                        isOneToOne: false
                        referencedRelation: "accounts"
                        referencedColumns: ["id"]
                    }
                ]
            }
            payments: {
                Row: {
                    id: string
                    company_id: string
                    payment_number: string
                    payment_type: string // 'receipt' | 'payment'
                    payment_method: string | null
                    date: string
                    partner_id: string | null
                    amount: number
                    currency_code: string | null
                    exchange_rate: number | null
                    account_id: string | null
                    reference_type: string | null
                    reference_id: string | null
                    description: string | null
                    cheque_number: string | null
                    cheque_date: string | null
                    bank_name: string | null
                    status: string | null
                    journal_entry_id: string | null
                    deleted_at: string | null
                    created_by: string | null
                    updated_by: string | null
                    created_at: string
                    updated_at: string
                }
                Insert: {
                    id?: string
                    company_id: string
                    payment_number: string
                    payment_type: string
                    payment_method?: string | null
                    date?: string
                    partner_id?: string | null
                    amount: number
                    currency_code?: string | null
                    exchange_rate?: number | null
                    account_id?: string | null
                    reference_type?: string | null
                    reference_id?: string | null
                    description?: string | null
                    cheque_number?: string | null
                    cheque_date?: string | null
                    bank_name?: string | null
                    status?: string | null
                    journal_entry_id?: string | null
                    created_by?: string | null
                    updated_by?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Update: {
                    id?: string
                    company_id?: string
                    payment_number?: string
                    payment_type?: string
                    payment_method?: string | null
                    date?: string
                    partner_id?: string | null
                    amount?: number
                    currency_code?: string | null
                    exchange_rate?: number | null
                    account_id?: string | null
                    reference_type?: string | null
                    reference_id?: string | null
                    description?: string | null
                    cheque_number?: string | null
                    cheque_date?: string | null
                    bank_name?: string | null
                    status?: string | null
                    journal_entry_id?: string | null
                    created_by?: string | null
                    updated_by?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "payments_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "payments_partner_id_fkey"
                        columns: ["partner_id"]
                        isOneToOne: false
                        referencedRelation: "partners"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "payments_account_id_fkey"
                        columns: ["account_id"]
                        isOneToOne: false
                        referencedRelation: "accounts"
                        referencedColumns: ["id"]
                    }
                ]
            }
            tax_codes: {
                Row: {
                    id: string
                    company_id: string
                    code: string
                    name_ar: string
                    name_en: string | null
                    rate: number
                    description: string | null
                    tax_type: string | null
                    calculation_method: string | null
                    is_default: boolean | null
                    is_active: boolean | null
                    applies_to: string | null
                    purchase_account_id: string | null
                    sales_account_id: string | null
                    tax_authority_code: string | null
                    deleted_at: string | null
                    created_by: string | null
                    created_at: string
                    updated_at: string
                    name: string | null
                }
                Insert: {
                    id?: string
                    company_id: string
                    code: string
                    name_ar: string
                    name_en?: string | null
                    rate?: number
                    description?: string | null
                    tax_type?: string | null
                    calculation_method?: string | null
                    is_default?: boolean | null
                    is_active?: boolean | null
                    applies_to?: string | null
                    purchase_account_id?: string | null
                    sales_account_id?: string | null
                    tax_authority_code?: string | null
                    created_by?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Update: {
                    id?: string
                    company_id?: string
                    code?: string
                    name_ar?: string
                    name_en?: string | null
                    rate?: number
                    description?: string | null
                    tax_type?: string | null
                    calculation_method?: string | null
                    is_default?: boolean | null
                    is_active?: boolean | null
                    applies_to?: string | null
                    purchase_account_id?: string | null
                    sales_account_id?: string | null
                    tax_authority_code?: string | null
                    created_by?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "tax_codes_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    }
                ]
            }
            expenses: {
                Row: {
                    id: string
                    company_id: string
                    account_id: string | null
                    category: string | null
                    date: string
                    amount: number
                    currency_code: string | null
                    description: string | null
                    receipt_url: string | null
                    is_recurring: boolean | null
                    recurring_interval: string | null
                    status: string | null
                    project_id: string | null
                    cost_center_id: string | null
                    deleted_at: string | null
                    created_by: string | null
                    created_at: string
                    updated_at: string
                }
                Insert: {
                    id?: string
                    company_id: string
                    account_id?: string | null
                    category?: string | null
                    date?: string
                    amount: number
                    currency_code?: string | null
                    description?: string | null
                    receipt_url?: string | null
                    is_recurring?: boolean | null
                    recurring_interval?: string | null
                    status?: string | null
                    project_id?: string | null
                    cost_center_id?: string | null
                    created_by?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Update: {
                    id?: string
                    company_id?: string
                    account_id?: string | null
                    category?: string | null
                    date?: string
                    amount?: number
                    currency_code?: string | null
                    description?: string | null
                    receipt_url?: string | null
                    is_recurring?: boolean | null
                    recurring_interval?: string | null
                    status?: string | null
                    project_id?: string | null
                    cost_center_id?: string | null
                    created_by?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "expenses_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "expenses_account_id_fkey"
                        columns: ["account_id"]
                        isOneToOne: false
                        referencedRelation: "accounts"
                        referencedColumns: ["id"]
                    }
                ]
            }
            projects: {
                Row: {
                    id: string
                    company_id: string
                    code: string
                    name_ar: string
                    name_en: string | null
                    description: string | null
                    start_date: string | null
                    end_date: string | null
                    budget: number | null
                    actual_cost: number | null
                    status: string | null
                    priority: string | null
                    manager_id: string | null
                    customer_id: string | null
                    is_active: boolean | null
                    is_billable: boolean | null
                    deleted_at: string | null
                    created_by: string | null
                    updated_by: string | null
                    created_at: string
                    updated_at: string
                    name: string | null
                }
                Insert: {
                    id?: string
                    company_id: string
                    code: string
                    name_ar: string
                    name_en?: string | null
                    description?: string | null
                    start_date?: string | null
                    end_date?: string | null
                    budget?: number | null
                    actual_cost?: number | null
                    status?: string | null
                    priority?: string | null
                    manager_id?: string | null
                    customer_id?: string | null
                    is_active?: boolean | null
                    is_billable?: boolean | null
                    created_by?: string | null
                    updated_by?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Update: {
                    id?: string
                    company_id?: string
                    code?: string
                    name_ar?: string
                    name_en?: string | null
                    description?: string | null
                    start_date?: string | null
                    end_date?: string | null
                    budget?: number | null
                    actual_cost?: number | null
                    status?: string | null
                    priority?: string | null
                    manager_id?: string | null
                    customer_id?: string | null
                    is_active?: boolean | null
                    is_billable?: boolean | null
                    created_by?: string | null
                    updated_by?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "projects_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    }
                ]
            }
            cost_centers: {
                Row: {
                    id: string
                    company_id: string
                    code: string
                    name_ar: string
                    name_en: string | null
                    description: string | null
                    parent_id: string | null
                    level: number | null
                    budget: number | null
                    manager_id: string | null
                    branch_id: string | null
                    is_active: boolean | null
                    deleted_at: string | null
                    created_at: string
                    updated_at: string
                    name: string | null
                }
                Insert: {
                    id?: string
                    company_id: string
                    code: string
                    name_ar: string
                    name_en?: string | null
                    description?: string | null
                    parent_id?: string | null
                    level?: number | null
                    budget?: number | null
                    manager_id?: string | null
                    branch_id?: string | null
                    is_active?: boolean | null
                    created_at?: string
                    updated_at?: string
                }
                Update: {
                    id?: string
                    company_id?: string
                    code?: string
                    name_ar?: string
                    name_en?: string | null
                    description?: string | null
                    parent_id?: string | null
                    level?: number | null
                    budget?: number | null
                    manager_id?: string | null
                    branch_id?: string | null
                    is_active?: boolean | null
                    created_at?: string
                    updated_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "cost_centers_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    }
                ]
            }
            addresses: {
                Row: {
                    id: string
                    company_id: string
                    entity_type: string
                    entity_id: string
                    address_type: string | null
                    label: string | null
                    address_line1: string
                    address_line2: string | null
                    city: string | null
                    state: string | null
                    postal_code: string | null
                    country: string | null
                    is_primary: boolean | null
                    is_active: boolean | null
                    created_at: string
                    updated_at: string
                }
                Insert: {
                    id?: string
                    company_id: string
                    entity_type: string
                    entity_id: string
                    address_type?: string | null
                    label?: string | null
                    address_line1: string
                    address_line2?: string | null
                    city?: string | null
                    state?: string | null
                    postal_code?: string | null
                    country?: string | null
                    is_primary?: boolean | null
                    is_active?: boolean | null
                    created_at?: string
                    updated_at?: string
                }
                Update: {
                    id?: string
                    company_id?: string
                    entity_type?: string
                    entity_id?: string
                    address_type?: string | null
                    label?: string | null
                    address_line1?: string
                    address_line2?: string | null
                    city?: string | null
                    state?: string | null
                    postal_code?: string | null
                    country?: string | null
                    is_primary?: boolean | null
                    is_active?: boolean | null
                    created_at?: string
                    updated_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "addresses_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    }
                ]
            }
            contacts: {
                Row: {
                    id: string
                    company_id: string
                    entity_type: string
                    entity_id: string
                    contact_type: string | null
                    name: string
                    title: string | null
                    department: string | null
                    phone: string | null
                    mobile: string | null
                    email: string | null
                    fax: string | null
                    is_primary: boolean | null
                    is_active: boolean | null
                    notes: string | null
                    created_at: string
                    updated_at: string
                }
                Insert: {
                    id?: string
                    company_id: string
                    entity_type: string
                    entity_id: string
                    contact_type?: string | null
                    name: string
                    title?: string | null
                    department?: string | null
                    phone?: string | null
                    mobile?: string | null
                    email?: string | null
                    fax?: string | null
                    is_primary?: boolean | null
                    is_active?: boolean | null
                    notes?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Update: {
                    id?: string
                    company_id?: string
                    entity_type?: string
                    entity_id?: string
                    contact_type?: string | null
                    name?: string
                    title?: string | null
                    department?: string | null
                    phone?: string | null
                    mobile?: string | null
                    email?: string | null
                    fax?: string | null
                    is_primary?: boolean | null
                    is_active?: boolean | null
                    notes?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "contacts_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    }
                ]
            }
            company_settings: {
                Row: {
                    company_id: string
                    invoice_prefix: string | null
                    purchase_prefix: string | null
                    voucher_prefix: string | null
                    journal_prefix: string | null
                    default_warehouse_id: string | null
                    default_branch_id: string | null
                    default_tax_rate: number | null
                    fiscal_year_start_month: number | null
                    number_format: Json | null
                    invoice_settings: Json | null
                    updated_at: string
                }
                Insert: {
                    company_id: string
                    invoice_prefix?: string | null
                    purchase_prefix?: string | null
                    voucher_prefix?: string | null
                    journal_prefix?: string | null
                    default_warehouse_id?: string | null
                    default_branch_id?: string | null
                    default_tax_rate?: number | null
                    fiscal_year_start_month?: number | null
                    number_format?: Json | null
                    invoice_settings?: Json | null
                    updated_at?: string
                }
                Update: {
                    company_id?: string
                    invoice_prefix?: string | null
                    purchase_prefix?: string | null
                    voucher_prefix?: string | null
                    journal_prefix?: string | null
                    default_warehouse_id?: string | null
                    default_branch_id?: string | null
                    default_tax_rate?: number | null
                    fiscal_year_start_month?: number | null
                    number_format?: Json | null
                    invoice_settings?: Json | null
                    updated_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "company_settings_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: true
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    }
                ]
            }
            user_permissions: {
                Row: {
                    id: string
                    user_company_id: string
                    module: string
                    can_view: boolean | null
                    can_create: boolean | null
                    can_edit: boolean | null
                    can_delete: boolean | null
                    can_approve: boolean | null
                    can_export: boolean | null
                    can_print: boolean | null
                    can_void: boolean | null
                    can_unpost: boolean | null
                    can_close_period: boolean | null
                    max_amount: number | null
                    require_approval_above: number | null
                    created_at: string
                    updated_at: string
                }
                Insert: {
                    id?: string
                    user_company_id: string
                    module: string
                    can_view?: boolean | null
                    can_create?: boolean | null
                    can_edit?: boolean | null
                    can_delete?: boolean | null
                    can_approve?: boolean | null
                    can_export?: boolean | null
                    can_print?: boolean | null
                    can_void?: boolean | null
                    can_unpost?: boolean | null
                    can_close_period?: boolean | null
                    max_amount?: number | null
                    require_approval_above?: number | null
                    created_at?: string
                    updated_at?: string
                }
                Update: {
                    id?: string
                    user_company_id?: string
                    module?: string
                    can_view?: boolean | null
                    can_create?: boolean | null
                    can_edit?: boolean | null
                    can_delete?: boolean | null
                    can_approve?: boolean | null
                    can_export?: boolean | null
                    can_print?: boolean | null
                    can_void?: boolean | null
                    can_unpost?: boolean | null
                    can_close_period?: boolean | null
                    max_amount?: number | null
                    require_approval_above?: number | null
                    created_at?: string
                    updated_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "user_permissions_user_company_id_fkey"
                        columns: ["user_company_id"]
                        isOneToOne: false
                        referencedRelation: "user_companies"
                        referencedColumns: ["id"]
                    }
                ]
            }
            price_lists: {
                Row: {
                    id: string
                    company_id: string
                    name_ar: string
                    name_en: string | null
                    description: string | null
                    is_active: boolean | null
                    created_at: string
                    updated_at: string
                }
                Insert: {
                    id?: string
                    company_id: string
                    name_ar: string
                    name_en?: string | null
                    description?: string | null
                    is_active?: boolean | null
                    created_at?: string
                    updated_at?: string
                }
                Update: {
                    id?: string
                    company_id?: string
                    name_ar?: string
                    name_en?: string | null
                    description?: string | null
                    is_active?: boolean | null
                    created_at?: string
                    updated_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "price_lists_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    }
                ]
            },
            price_list_items: {
                Row: {
                    id: string
                    price_list_id: string
                    product_id: string
                    price: number
                    min_quantity: number | null
                    created_at: string
                    updated_at: string
                }
                Insert: {
                    id?: string
                    price_list_id: string
                    product_id: string
                    price: number
                    min_quantity?: number | null
                    created_at?: string
                    updated_at?: string
                }
                Update: {
                    id?: string
                    price_list_id?: string
                    product_id?: string
                    price?: number
                    min_quantity?: number | null
                    created_at?: string
                    updated_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "price_list_items_price_list_id_fkey"
                        columns: ["price_list_id"]
                        isOneToOne: false
                        referencedRelation: "price_lists"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "price_list_items_product_id_fkey"
                        columns: ["product_id"]
                        isOneToOne: false
                        referencedRelation: "products"
                        referencedColumns: ["id"]
                    }
                ]
            },
            period_closings: {
                Row: {
                    id: string
                    company_id: string
                    fiscal_year_id: string
                    period_name: string
                    start_date: string
                    end_date: string
                    status: string // 'open' | 'closed'
                    closed_at: string | null
                    closed_by: string | null
                    notes: string | null
                    created_at: string
                    updated_at: string
                }
                Insert: {
                    id?: string
                    company_id: string
                    fiscal_year_id: string
                    period_name: string
                    start_date: string
                    end_date: string
                    status: string
                    closed_at?: string | null
                    closed_by?: string | null
                    notes?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Update: {
                    id?: string
                    company_id?: string
                    fiscal_year_id?: string
                    period_name?: string
                    start_date?: string
                    end_date?: string
                    status?: string
                    closed_at?: string | null
                    closed_by?: string | null
                    notes?: string | null
                    created_at?: string
                    updated_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "period_closings_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    },
                    {
                        foreignKeyName: "period_closings_fiscal_year_id_fkey"
                        columns: ["fiscal_year_id"]
                        isOneToOne: false
                        referencedRelation: "fiscal_years"
                        referencedColumns: ["id"]
                    }
                ]
            },
            trial_balance_snapshots: {
                Row: {
                    id: string
                    company_id: string
                    date: string
                    period_name: string | null
                    data: Json
                    created_by: string | null
                    created_at: string
                }
                Insert: {
                    id?: string
                    company_id: string
                    date: string
                    period_name?: string | null
                    data: Json
                    created_by?: string | null
                    created_at?: string
                }
                Update: {
                    id?: string
                    company_id?: string
                    date?: string
                    period_name?: string | null
                    data?: Json
                    created_by?: string | null
                    created_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "trial_balance_snapshots_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    }
                ]
            },
            document_sequences: {
                Row: {
                    id: string
                    company_id: string
                    document_type: string
                    prefix: string | null
                    current_value: number
                    padding: number
                    fiscal_year_suffix: boolean | null
                    created_at: string
                    updated_at: string
                }
                Insert: {
                    id?: string
                    company_id: string
                    document_type: string
                    prefix?: string | null
                    current_value?: number
                    padding?: number
                    fiscal_year_suffix?: boolean | null
                    created_at?: string
                    updated_at?: string
                }
                Update: {
                    id?: string
                    company_id?: string
                    document_type?: string
                    prefix?: string | null
                    current_value?: number
                    padding?: number
                    fiscal_year_suffix?: boolean | null
                    created_at?: string
                    updated_at?: string
                }
                Relationships: [
                    {
                        foreignKeyName: "document_sequences_company_id_fkey"
                        columns: ["company_id"]
                        isOneToOne: false
                        referencedRelation: "companies"
                        referencedColumns: ["id"]
                    }
                ]
            }
        }
        Views: {
            [_ in never]: never
        }
        Functions: {
            get_auth_company_id: {
                Args: Record<PropertyKey, never>
                Returns: string
            }
        }
        Enums: {
            [_ in never]: never
        }
        CompositeTypes: {
            [_ in never]: never
        }
    }
}
