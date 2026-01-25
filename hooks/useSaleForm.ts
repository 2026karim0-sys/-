import { useState, useMemo, useCallback } from 'react';
import { SaleItem } from '../types/sales';

// Define a minimal interface for the product/inventory item to avoid dependency cycles if possible
// or import from types if it exists
interface InventoryItem {
  id: string;
  name: string;
  sku?: string;
  price?: number;
  costPrice?: number;
  // other fields
}

export const useSaleForm = (defaultTaxRate: number = 15, initialItems: SaleItem[] = []) => {
  const [items, setItems] = useState<SaleItem[]>(initialItems);

  const calculateItemValues = (quantity: number, price: number, rate: number) => {
    const subtotal = quantity * price;
    const taxAmount = subtotal * (rate / 100);
    const total = subtotal + taxAmount;
    return { subtotal, taxAmount, total };
  };

  const totals = useMemo(() => {
    const subTotal = items.reduce((sum, item) => sum + (item.quantity * item.unitPrice), 0);
    const taxTotal = items.reduce((sum, item) => sum + (item.taxAmount || 0), 0);
    return {
      subTotal,
      taxTotal,
      grandTotal: subTotal + taxTotal,
      itemCount: items.length
    };
  }, [items]);

  const addItem = useCallback((product: InventoryItem) => {
    const existing = items.find(i => i.productId === product.id);
    if (existing) {
      setItems(prev => prev.map(i => {
        if (i.productId === product.id) {
          const newQty = i.quantity + 1;
          const { taxAmount, total } = calculateItemValues(newQty, i.unitPrice, i.taxRate || defaultTaxRate);
          return {
            ...i,
            quantity: newQty,
            taxAmount,
            total
          };
        }
        return i;
      }));
    } else {
      const itemPrice = product.price || 0;
      const { taxAmount, total } = calculateItemValues(1, itemPrice, defaultTaxRate);

      const newItem: SaleItem = {
        id: `SI-${Date.now()}-${Math.random().toString(36).substr(2, 9)}`,
        productId: product.id,
        productSku: product.sku || '',
        productName: product.name,
        quantity: 1,
        unitPrice: itemPrice,
        taxRate: defaultTaxRate,
        taxAmount: taxAmount,
        total: total
      };
      setItems(prev => [...prev, newItem]);
    }
  }, [items, defaultTaxRate]);

  const updateItem = useCallback((id: string, field: keyof SaleItem, value: any) => {
    setItems(prev => prev.map(item => {
      if (item.id === id) {
        const updatedItem = { ...item, [field]: value };

        // Recalculate if driven fields change
        if (field === 'quantity' || field === 'unitPrice' || field === 'taxRate') {
          const qty = field === 'quantity' ? value : item.quantity;
          const price = field === 'unitPrice' ? value : item.unitPrice;
          const rate = field === 'taxRate' ? value : (item.taxRate || defaultTaxRate);

          const { taxAmount, total } = calculateItemValues(Number(qty), Number(price), Number(rate));
          updatedItem.quantity = Number(qty);
          updatedItem.unitPrice = Number(price);
          updatedItem.taxRate = Number(rate);
          updatedItem.taxAmount = taxAmount;
          updatedItem.total = total;
        }
        return updatedItem;
      }
      return item;
    }));
  }, [defaultTaxRate]);

  const removeItem = useCallback((id: string) => {
    setItems(prev => prev.filter(i => i.id !== id));
  }, []);

  const resetForm = useCallback(() => setItems([]), []);

  return { items, totals, addItem, updateItem, removeItem, resetForm };
};
