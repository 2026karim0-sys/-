/**
 * MultiImageUpload - رفع صور متعددة للمنتج
 * يدعم رفع 3 صور لتصوير المنتج من زوايا مختلفة
 */

import React from 'react';
import { ImagePlus, X } from 'lucide-react';

interface MultiImageUploadProps {
    images: string[];
    onImagesChange: (images: string[]) => void;
}

const MultiImageUpload: React.FC<MultiImageUploadProps> = ({
    images,
    onImagesChange
}) => {
    // Ensure we always have 3 slots
    const imageSlots = [...images, '', '', ''].slice(0, 3);

    const handleImageChange = (index: number, e: React.ChangeEvent<HTMLInputElement>) => {
        const file = e.target.files?.[0];
        if (file) {
            const url = URL.createObjectURL(file);
            const newImages = [...imageSlots];
            newImages[index] = url;
            onImagesChange(newImages.filter(Boolean));
        }
    };

    const handleRemoveImage = (index: number) => {
        const newImages = [...imageSlots];
        newImages[index] = '';
        onImagesChange(newImages.filter(Boolean));
    };

    const labels = ['الصورة الرئيسية', 'صورة إضافية 1', 'صورة إضافية 2'];

    return (
        <div className="flex justify-center gap-4">
            {imageSlots.map((imageUrl, index) => (
                <label key={index} className="relative cursor-pointer group">
                    <div className={`w-20 h-20 rounded-xl border-2 border-dashed flex flex-col items-center justify-center transition-all ${imageUrl
                            ? 'border-primary bg-primary/5'
                            : 'border-gray-300 dark:border-gray-700 hover:border-primary hover:bg-primary/5'
                        }`}>
                        {imageUrl ? (
                            <>
                                <img
                                    src={imageUrl}
                                    alt={`Product ${index + 1}`}
                                    className="w-full h-full object-cover rounded-xl"
                                />
                                <button
                                    type="button"
                                    onClick={(e) => {
                                        e.preventDefault();
                                        e.stopPropagation();
                                        handleRemoveImage(index);
                                    }}
                                    className="absolute -top-2 -right-2 w-5 h-5 bg-rose-500 text-white rounded-full flex items-center justify-center shadow-lg hover:bg-rose-600 transition-colors"
                                >
                                    <X size={12} />
                                </button>
                            </>
                        ) : (
                            <div className="text-center p-1">
                                <ImagePlus className="w-6 h-6 mx-auto text-gray-400 group-hover:text-primary transition-colors" />
                                <span className="text-[7px] font-bold text-gray-400 mt-0.5 block leading-tight">
                                    {index === 0 ? 'رئيسية' : `إضافية ${index}`}
                                </span>
                            </div>
                        )}
                    </div>
                    <input
                        type="file"
                        accept="image/*"
                        className="hidden"
                        onChange={(e) => handleImageChange(index, e)}
                    />
                    <span className="block text-center text-[7px] font-bold text-gray-400 mt-1">
                        {labels[index]}
                    </span>
                </label>
            ))}
        </div>
    );
};

export default MultiImageUpload;
