
import React from 'react';
import { useApp } from '../../context/AppContext';

interface ButtonProps extends React.ButtonHTMLAttributes<HTMLButtonElement> {
  variant?: 'primary' | 'secondary' | 'danger' | 'success' | 'ghost' | 'outline';
  size?: 'sm' | 'md' | 'lg';
  icon?: React.ReactNode;
  loading?: boolean;
  fullWidth?: boolean;
}

const Button: React.FC<ButtonProps> = ({
  children,
  variant = 'primary',
  size = 'md',
  icon,
  loading,
  fullWidth,
  className = '',
  ...props
}) => {
  const { theme } = useApp();

  const baseStyles = "inline-flex items-center justify-center font-black uppercase tracking-widest transition-all duration-200 active:scale-[0.97] disabled:opacity-50 disabled:pointer-events-none btn-ripple touch-feedback";

  const variants = {
    primary: "btn-primary-dynamic shadow-lg shadow-primary/20",
    secondary: theme === 'light'
      ? "bg-slate-100 text-slate-700 hover:bg-slate-200"
      : "bg-slate-800 text-slate-200 hover:bg-slate-700",
    danger: "bg-red-600 text-white shadow-lg shadow-red-500/20 hover:bg-red-700",
    success: "bg-emerald-600 text-white shadow-lg shadow-emerald-500/20 hover:bg-emerald-700",
    outline: "border border-primary text-primary hover:bg-primary/5",
    ghost: "text-primary hover:bg-primary/5"
  };

  // Improved sizes for better touch targets (minimum 44px height)
  const sizes = {
    sm: "px-4 py-2.5 text-[9px] rounded-lg gap-1.5 min-h-[40px]",
    md: "px-6 py-3 text-[10px] rounded-xl gap-2 min-h-[48px]",
    lg: "px-8 py-4 text-[11px] rounded-2xl gap-3 min-h-[56px]"
  };

  return (
    <button
      className={`${baseStyles} ${variants[variant]} ${sizes[size]} ${fullWidth ? 'w-full' : ''} ${className}`}
      disabled={loading}
      {...props}
    >
      {loading ? (
        <div className="w-3 h-3 border-2 border-current border-t-transparent rounded-full animate-spin" />
      ) : icon}
      {children}
    </button>
  );
};

export default Button;
