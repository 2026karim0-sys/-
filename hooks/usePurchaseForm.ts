import { useState, useMemo, useCallback } from 'react';
import { PurchaseItem } from '../types/purchases';

interface InventoryItem {
  id: string;
  name: string;
  cost?: number;
  price?: number;
  // ...
}

export const usePurchaseForm = (defaultTaxRate: number = 15, initialItems: PurchaseItem[] = []) => {
  const [items, setItems] = useState<PurchaseItem[]>(initialItems);

  const calculateItemValues = (quantity: number, cost: number, rate: number) => {
    const subtotal = quantity * cost;
    const taxAmount = subtotal * (rate / 100);
    const total = subtotal + taxAmount;
    return { subtotal, taxAmount, total };
  };

  const totals = useMemo(() => {
    const subTotal = items.reduce((sum, item) => sum + (item.quantity * item.costPrice), 0);
    const taxTotal = items.reduce((sum, item) => sum + (item.taxAmount || 0), 0);
    return {
      subTotal,
      taxTotal,
      grandTotal: subTotal + taxTotal,
      itemCount: items.length
    };
  }, [items]);

  const addItem = useCallback((inventoryItem: InventoryItem, warehouseId: string) => {
    const existing = items.find(i => i.productId === inventoryItem.id && i.warehouseId === warehouseId);
    if (existing) {
      setItems(prev => prev.map(i => {
        if (i.productId === inventoryItem.id && i.warehouseId === warehouseId) {
          const newQty = i.quantity + 1;
          const { taxAmount, total } = calculateItemValues(newQty, i.costPrice, i.taxRate || defaultTaxRate);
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
      const itemCost = inventoryItem.cost || 0;
      const { taxAmount, total } = calculateItemValues(1, itemCost, defaultTaxRate);

      const newItem: PurchaseItem = {
        id: `PI-${Date.now()}-${Math.random().toString(36).substr(2, 9)}`,
        productId: inventoryItem.id,
        productName: inventoryItem.name,
        quantity: 1,
        costPrice: itemCost,
        taxRate: defaultTaxRate,
        taxAmount: taxAmount,
        total: total,
        warehouseId: warehouseId
      };
      setItems(prev => [...prev, newItem]);
    }
  }, [items, defaultTaxRate]);

  const updateItem = useCallback((id: string, field: keyof PurchaseItem, value: any) => {
    setItems(prev => prev.map(item => {
      if (item.id === id) {
        const updatedItem = { ...item, [field]: value };

        if (field === 'quantity' || field === 'costPrice' || field === 'taxRate') {
          const qty = field === 'quantity' ? value : item.quantity;
          const cost = field === 'costPrice' ? value : item.costPrice;
          const rate = field === 'taxRate' ? value : (item.taxRate || defaultTaxRate);

          const { taxAmount, total } = calculateItemValues(Number(qty), Number(cost), Number(rate));
          updatedItem.quantity = Number(qty);
          updatedItem.costPrice = Number(cost);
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

  const resetItems = useCallback(() => setItems([]), []);

  return {
    items,
    totals,
    addItem,
    updateItem,
    removeItem,
    resetItems
  };
};
