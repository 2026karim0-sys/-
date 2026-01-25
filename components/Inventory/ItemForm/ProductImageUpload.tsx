import React from 'react';
import { ImagePlus, X } from 'lucide-react';

interface ProductImageUploadProps {
    imageUrl: string;
    onImageChange: (e: React.ChangeEvent<HTMLInputElement>) => void;
    onImageRemove: () => void;
}

const ProductImageUpload: React.FC<ProductImageUploadProps> = ({
    imageUrl,
    onImageChange,
    onImageRemove
}) => {
    return (
        <div className="flex justify-center">
            <label className="relative cursor-pointer group">
                <div className={`w-24 h-24 rounded-xl border-2 border-dashed flex items-center justify-center transition-all ${imageUrl
                        ? 'border-primary bg-primary/5'
                        : 'border-gray-300 dark:border-gray-700 hover:border-primary hover:bg-primary/5'
                    }`}>
                    {imageUrl ? (
                        <>
                            <img
                                src={imageUrl}
                                alt="Product"
                                className="w-full h-full object-cover rounded-xl"
                            />
                            <button
                                type="button"
                                onClick={(e) => {
                                    e.preventDefault();
                                    onImageRemove();
                                }}
                                className="absolute -top-2 -right-2 w-6 h-6 bg-rose-500 text-white rounded-full flex items-center justify-center shadow-lg hover:bg-rose-600 transition-colors"
                            >
                                <X size={14} />
                            </button>
                        </>
                    ) : (
                        <div className="text-center">
                            <ImagePlus className="w-8 h-8 mx-auto text-gray-400 group-hover:text-primary transition-colors" />
                            <span className="text-[8px] font-bold text-gray-400 mt-1 block">إضافة صورة</span>
                        </div>
                    )}
                </div>
                <input
                    type="file"
                    accept="image/*"
                    className="hidden"
                    onChange={onImageChange}
                />
            </label>
        </div>
    );
};

export default ProductImageUpload;
