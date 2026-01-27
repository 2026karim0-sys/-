# Purchases Module Specification (AL-Zahra System)

## 1. Overview
The Purchases module is responsible for managing supplier orders, incoming stock, and relating accounting entries. 

## 2. UI Components
| Component | Responsibility | Status |
|-----------|----------------|--------|
| `PurchaseList` (`PurchaseExcelGrid`) | High-performance grid for viewing and searching invoices. | Existing (Needs refresh) |
| `PurchaseForm` (`PurchaseFormModal`) | Complex form for Header + Multi-item entry. | Existing (Needs upgrade) |
| `PurchaseToolbar` | Filtering by Tab (All, Credit, Returns) and Search. | Existing |
| `PurchaseStats` | Quick metrics (Total purchases, Debt, Overdue). | Existing |
| `SupplierPaymentModal` | Recording payments against credit invoices. | Existing |
| `PurchaseReturnForm` | Handling product returns to suppliers. | Partially Implemented |

## 3. Data Terminology (AR/EN)
| Arabic | English | DB Column / Type |
|--------|---------|------------------|
| رقم الفاتورة | Bill Number | `bill_number` |
| المورد | Supplier | `supplier_id` (Partners table) |
| التاريخ | Date | `date` |
| تاريخ الاستحقاق | Due Date | `due_date` |
| المستودع | Warehouse | `warehouse_id` |
| الحالة | Status | `status` (draft, ordered, received, posted, void) |
| طريقة الدفع | Payment Method | `payment_method` (cash, credit, bank) |
| العملة | Currency | `currency_code` (SAR, USD, etc.) |
| الإجمالي | Grand Total | `grand_total` |
| المبلغ المدفوع | Paid Amount | `paid_amount` |
| المبلغ المتبقي | Remaining Amount | `remaining_amount` (Generated) |

## 4. Database Schema Mapping
- **Table: `purchases`** (Header)
    - `id`: UUID (PK)
    - `company_id`: UUID (Tenant Isolation)
    - `bill_number`: TEXT (Unique per company)
    - `status`: `PurchaseStatus` (Constraint: draft, ordered, received, posted, void)
    - `payment_status`: `unpaid`, `partial`, `paid` (Handled by Trigger)
  
- **Table: `purchase_items`** (Details)
    - `purchase_id`: UUID (FK)
    - `product_id`: UUID (FK) -> `products`
    - `quantity`: NUMERIC
    - `cost_price`: NUMERIC
    - `tax_amount`: NUMERIC (Generated)
    - `total`: NUMERIC (Generated)

## 5. Business Logic Requirements

### A. Stock Movement (Triggers)
- When a purchase status changes to **'received'** or **'posted'**:
    - Increase `product_stock.quantity` for the selected warehouse.
    - Create a record in `stock_movements`.
    - Update `products.cost_price` using WAC (Weighted Average Cost).

### B. Accounting (Triggers/Functions)
- When a purchase is **'posted'**:
    - Create `journal_entries`:
        - **DR** Inventory Account (Stock)
        - **CR** Cash/Bank (if cash) OR Supplier Balance (if credit).
    - Update `partners.current_balance`.

### C. Validations
- Cannot delete a `posted` invoice without unposting first.
- Cannot unpost if stock becomes negative (optional check).

## 6. Implementation Strategy
1. **Refactor Service**: Ensure `PurchasesService` uses the latest schema and handles errors gracefully.
2. **Upgrade Form**: Improve the item entry UX (Excel-like behavior, barcode scanner support).
3. **Verify RLS**: Test that users only see purchases for their allowed companies/branches.
