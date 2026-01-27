/** @type {import('tailwindcss').Config} */
export default {
    darkMode: 'class',
    content: [
        "./index.html",
        "./src/**/*.{js,ts,jsx,tsx}",
        "./components/**/*.{js,ts,jsx,tsx}",
        "./pages/**/*.{js,ts,jsx,tsx}",
        "./context/**/*.{js,ts,jsx,tsx}",
        "./App.tsx",
        "./main.tsx"
    ],
    theme: {
        extend: {
            colors: {
                // ===== THEME DRIVEN COLORS =====
                primary: {
                    DEFAULT: 'var(--theme-primary, #b5a387)',
                    50: 'var(--theme-primary-50, #faf8f5)',
                    100: 'var(--theme-primary-100, #f5f1ea)',
                    200: 'var(--theme-primary-200, #ebe5d9)',
                    300: 'var(--theme-primary-300, #ddd4c3)',
                    400: 'var(--theme-primary-400, #c9bca5)',
                    500: 'var(--theme-primary, #b5a387)',
                    600: 'var(--theme-primary-dark, #9d8a6d)',
                    700: '#857358',
                    800: '#6d5d48',
                    900: '#5a4d3c',
                    950: '#2d261e',
                },
                secondary: {
                    DEFAULT: 'var(--theme-text-secondary, #64748b)',
                    50: '#f8fafc',
                    100: '#f1f5f9',
                    200: '#e2e8f0',
                    300: '#cbd5e1',
                    400: '#94a3b8',
                    500: 'var(--theme-text-secondary, #64748b)',
                    600: '#475569',
                    700: '#334155',
                    800: '#1e293b',
                    900: '#0f172a',
                    950: '#020617',
                },
                // ===== SURFACE =====
                surface: {
                    light: 'var(--theme-bg-card, #ffffff)',
                    DEFAULT: 'var(--theme-bg-primary, #f8fafc)',
                    dark: 'var(--theme-bg-secondary, #0f172a)',
                },
                // ===== SEMANTIC =====
                success: {
                    DEFAULT: 'var(--theme-success, #10b981)',
                    50: '#ecfdf5',
                    600: '#059669',
                },
                warning: {
                    DEFAULT: 'var(--theme-warning, #f59e0b)',
                    50: '#fffbeb',
                    600: '#d97706',
                },
                error: {
                    DEFAULT: 'var(--theme-error, #ef4444)',
                    50: '#fef2f2',
                    600: '#dc2626',
                },
                info: {
                    DEFAULT: 'var(--theme-info, #0ea5e9)',
                    50: '#f0f9ff',
                    600: '#0284c7',
                },
                accent: {
                    DEFAULT: 'var(--theme-accent, #ea580c)',
                    light: 'var(--theme-accent-light, #f97316)',
                }
            },
            // ===== SHADOWS =====
            boxShadow: {
                'soft': '0 2px 15px -3px rgba(0, 0, 0, 0.07), 0 10px 20px -2px rgba(0, 0, 0, 0.04)',
                'soft-lg': '0 10px 40px -10px rgba(0, 0, 0, 0.1)',
                'inner-soft': 'inset 0 2px 4px 0 rgba(0, 0, 0, 0.05)',
                'glow': '0 0 20px rgba(181, 163, 135, 0.3)',
                'glow-primary': '0 0 20px var(--theme-glow, rgba(181, 163, 135, 0.3))',
            },
            // ===== BORDER RADIUS =====
            borderRadius: {
                'xl': '1rem',
                '2xl': '1.5rem',
                '3xl': '2rem',
            },
            // ===== FONTS =====
            fontFamily: {
                'sans': ['Inter', 'Tajawal', 'system-ui', 'sans-serif'],
                'arabic': ['Tajawal', 'Cairo', 'sans-serif'],
            },
        },
    },
    plugins: [],
}
