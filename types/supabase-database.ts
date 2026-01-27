import {
    Sale, SaleItem,
    Purchase, PurchaseItem,
    Voucher,
    Customer, Supplier,
    Product, ProductStock,
    Category,
    Company, Branch, Warehouse,
    Account, JournalEntry, JournalEntryLine,
    ExchangeRate,
    Unit, StockMovement,
    InsertType // Import the helper
} from './database';

export interface Database {
    public: {
        Tables: {
            account_types: {
                Row: { id: string; name: string; name_en: string; code: string; };
                Insert: { id?: string; name: string; name_en: string; code: string; };
                Update: { id?: string; name?: string; name_en?: string; code?: string; };
            };
            sales: {
                Row: Sale;
                Insert: InsertType<Sale>;
                Update: Partial<Sale>;
            };
            sale_items: {
                Row: SaleItem;
                Insert: InsertType<SaleItem>;
                Update: Partial<SaleItem>;
            };
            purchases: {
                Row: Purchase;
                Insert: InsertType<Purchase>;
                Update: Partial<Purchase>;
            };
            purchase_items: {
                Row: PurchaseItem;
                Insert: InsertType<PurchaseItem>;
                Update: Partial<PurchaseItem>;
            };
            vouchers: {
                Row: Voucher;
                Insert: InsertType<Voucher>;
                Update: Partial<Voucher>;
            };
            partners: {
                Row: Customer | Supplier;
                Insert: Customer | Supplier;
                Update: Partial<Customer | Supplier>;
            };
            products: {
                Row: Product;
                Insert: Product;
                Update: Partial<Product>;
            };
            product_stock: {
                Row: ProductStock;
                Insert: ProductStock;
                Update: Partial<ProductStock>;
            };
            categories: {
                Row: Category;
                Insert: Category;
                Update: Partial<Category>;
            };
            companies: {
                Row: Company;
                Insert: Company;
                Update: Partial<Company>;
            };
            branches: {
                Row: Branch;
                Insert: Branch;
                Update: Partial<Branch>;
            };
            warehouses: {
                Row: Warehouse;
                Insert: Warehouse;
                Update: Partial<Warehouse>;
            };
            accounts: {
                Row: Account;
                Insert: Account;
                Update: Partial<Account>;
            };
            journal_entries: {
                Row: JournalEntry;
                Insert: JournalEntry;
                Update: Partial<JournalEntry>;
            };
            journal_entry_lines: {
                Row: JournalEntryLine;
                Insert: JournalEntryLine;
                Update: Partial<JournalEntryLine>;
            };
            exchange_rates: {
                Row: ExchangeRate;
                Insert: InsertType<ExchangeRate>;
                Update: Partial<ExchangeRate>;
            };
            units: {
                Row: Unit;
                Insert: InsertType<Unit>;
                Update: Partial<Unit>;
            };
            stock_movements: {
                Row: StockMovement;
                Insert: InsertType<StockMovement>;
                Update: Partial<StockMovement>;
            };
            fiscal_years: {
                Row: import('./database').FiscalPeriod; // Assuming FiscalPeriod maps to fiscal_years, or check database.ts
                Insert: import('./database').FiscalPeriod;
                Update: Partial<import('./database').FiscalPeriod>;
            };
        }
    }
}
