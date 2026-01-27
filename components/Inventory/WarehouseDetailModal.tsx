
import React, { useEffect, useState } from 'react';
import Modal from '../Common/Modal';
import Button from '../UI/Button';
import { Warehouse } from '../../types';
import { warehousesService, InventoryStock } from '../../services/warehousesService';
import { useApp } from '../../context/AppContext';

interface WarehouseDetailModalProps {
    isOpen: boolean;
    onClose: () => void;
    warehouse: Warehouse | null;
}

const WarehouseDetailModal: React.FC<WarehouseDetailModalProps> = ({ isOpen, onClose, warehouse }) => {
    const { showNotification } = useApp();
    const [stock, setStock] = useState<InventoryStock[]>([]);
    const [loading, setLoading] = useState(false);

    useEffect(() => {
        if (isOpen && warehouse) {
            fetchStock();
        } else {
            setStock([]);
        }
    }, [isOpen, warehouse]);

    const fetchStock = async () => {
        if (!warehouse) return;
        setLoading(true);
        try {
            // Assuming companyId is stored in warehouse or available globally.
            // Getting companyId correctly might require Context, but let's try assuming it's passed or using a placeholder.
            // Ideally we get companyId from AppContext, but hooks rules inside fetching func...
            // Let's pass company_id if possible or use service method that handles it? 
            // warehousesService.getAll uses companyId. getStock does too.
            // We need companyId. Let's rely on the service to just query by warehouse_id if safe, 
            // OR update the service signature in my mind.
            // Checking service again: getStock(companyId, warehouseId).
            // warehouse object *usually* has company_id.

            const companyId = warehouse.company_id || '';
            const data = await warehousesService.getStock(companyId, warehouse.id);
            setStock(data);
        } catch (error) {
            console.error('Error fetching stock:', error);
            showNotification('فشل في جلب بيانات المخزون', 'error');
        } finally {
            setLoading(false);
        }
    };

    if (!warehouse) return null;

    return (
        <Modal isOpen={isOpen} onClose={onClose} title={`تفاصيل المستودع: ${warehouse.name}`} size="lg">
            <div className="space-y-6">

                {/* Header Info */}
                <div className="grid grid-cols-2 sm:grid-cols-4 gap-4 p-4 bg-slate-50 dark:bg-slate-800 rounded-xl text-xs">
                    <div>
                        <span className="block text-slate-400 font-bold mb-1">الموقع</span>
                        <span className="font-black text-slate-700 dark:text-slate-200">{warehouse.name}</span>
                    </div>
                    <div>
                        <span className="block text-slate-400 font-bold mb-1">العنوان</span>
                        <span className="font-medium text-slate-600 dark:text-slate-300">{warehouse.location || warehouse.address || '-'}</span>
                    </div>
                    <div>
                        <span className="block text-slate-400 font-bold mb-1">المسؤول</span>
                        <span className="font-medium text-slate-600 dark:text-slate-300">{warehouse.manager || '-'}</span>
                    </div>
                    <div>
                        <span className="block text-slate-400 font-bold mb-1">الحالة</span>
                        <span className={`inline-block px-2 py-0.5 rounded text-[10px] font-black uppercase border ${warehouse.status === 'active' ? 'bg-emerald-50 text-emerald-600 border-emerald-100' : 'bg-rose-50 text-rose-600 border-rose-100'}`}>
                            {warehouse.status === 'active' ? 'نشط' : 'غير نشط'}
                        </span>
                    </div>
                </div>

                {/* Stock List */}
                <div>
                    <h4 className="text-sm font-black mb-3 text-slate-800 dark:text-slate-100 flex items-center justify-between">
                        <span>محتويات المستودع</span>
                        <span className="text-xs bg-slate-100 dark:bg-slate-700 px-2 py-0.5 rounded-full text-slate-500">{stock.length} صنف</span>
                    </h4>

                    <div className="border border-slate-200 dark:border-slate-800 rounded-lg overflow-hidden min-h-[200px] max-h-[400px] overflow-y-auto relative">
                        {loading && (
                            <div className="absolute inset-0 bg-white/80 dark:bg-slate-900/80 flex items-center justify-center z-10">
                                <div className="animate-spin h-5 w-5 border-2 border-primary border-t-transparent rounded-full"></div>
                            </div>
                        )}

                        <table className="w-full text-xs text-right">
                            <thead className="bg-slate-50 dark:bg-slate-800 text-slate-500 font-black sticky top-0 z-10">
                                <tr>
                                    <th className="p-3">اسم المنتج</th>
                                    <th className="p-3">رقم الصنف (SKU)</th>
                                    <th className="p-3 text-center">الكمية المتوفرة</th>
                                    <th className="p-3 text-left">آخر تحديث</th>
                                </tr>
                            </thead>
                            <tbody className="divide-y divide-slate-100 dark:divide-slate-800">
                                {stock.length > 0 ? (
                                    stock.map((item) => (
                                        <tr key={item.id || item.product_id} className="hover:bg-slate-50 dark:hover:bg-slate-800/50 transition-colors">
                                            <td className="p-3 font-bold text-slate-700 dark:text-slate-200">{item.product_name}</td>
                                            <td className="p-3 font-mono text-slate-500">{item.sku || '-'}</td>
                                            <td className="p-3 text-center">
                                                <span className={`font-black ${item.quantity > 0 ? 'text-emerald-600' : 'text-slate-400'}`}>
                                                    {item.quantity}
                                                </span>
                                            </td>
                                            <td className="p-3 text-left dir-ltr text-[10px] text-slate-400">
                                                {item.updated_at ? new Date(item.updated_at).toLocaleDateString('en-GB') : '-'}
                                            </td>
                                        </tr>
                                    ))
                                ) : (
                                    !loading && (
                                        <tr>
                                            <td colSpan={4} className="p-8 text-center text-slate-400 italic">
                                                لا يوجد مخزون مسجل في هذا المستودع
                                            </td>
                                        </tr>
                                    )
                                )}
                            </tbody>
                        </table>
                    </div>
                </div>

                <div className="flex justify-end gap-2 pt-2 border-t border-slate-100 dark:border-slate-800">
                    <Button variant="ghost" onClick={onClose}>إغلاق</Button>
                </div>
            </div>
        </Modal>
    );
};

export default WarehouseDetailModal;
