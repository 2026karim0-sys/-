import React, { createContext, useContext, useState, useEffect, useCallback } from 'react';
import { getThemeById, applyTheme as utilsApplyTheme } from '../../utils/themes';
import { ThemeSettings } from '../../types/settings-extended';

type ThemeMode = 'light' | 'dark';

interface ThemeContextValue {
    mode: ThemeMode;
    toggleMode: () => void;
    setMode: (mode: ThemeMode) => void;

    // Extended capabilities
    currentThemeId: string;
    setThemeId: (id: string) => void;
    applyTheme: (themeSettings: ThemeSettings) => void;
}

const ThemeContext = createContext<ThemeContextValue | undefined>(undefined);

export const ThemeProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
    // Mode State
    const [mode, setModeState] = useState<ThemeMode>(() => {
        const saved = localStorage.getItem('theme_mode');
        return (saved === 'dark' || saved === 'light') ? saved : 'light';
    });

    // Theme ID State
    const [currentThemeId, setCurrentThemeId] = useState<string>(() => {
        return localStorage.getItem('theme_id') || 'midnight-ocean';
    });

    // Effect to apply mode class
    useEffect(() => {
        if (mode === 'dark') {
            document.documentElement.classList.add('dark');
        } else {
            document.documentElement.classList.remove('dark');
        }
        localStorage.setItem('theme_mode', mode);
    }, [mode]);

    // Effect to apply theme colors
    useEffect(() => {
        const themeObj = getThemeById(currentThemeId);
        if (themeObj) {
            utilsApplyTheme(themeObj);
            localStorage.setItem('theme_id', currentThemeId);
        }
    }, [currentThemeId]);

    const setMode = useCallback((newMode: ThemeMode) => setModeState(newMode), []);
    const toggleMode = useCallback(() => setModeState(prev => prev === 'light' ? 'dark' : 'light'), []);
    const setThemeId = useCallback((id: string) => setCurrentThemeId(id), []);

    const applyTheme = useCallback((settings: ThemeSettings) => {
        // Apply mode if specified (handle 'system' by defaulting to light)
        if (settings.mode && settings.mode !== 'system') {
            setModeState(settings.mode);
        } else if (settings.mode === 'system') {
            // Use system preference
            const prefersDark = window.matchMedia('(prefers-color-scheme: dark)').matches;
            setModeState(prefersDark ? 'dark' : 'light');
        }

        // Apply custom font if specified
        if (settings.fontFamily) {
            document.documentElement.style.setProperty('--font-family', settings.fontFamily);
        }

        // If a theme ID is specified, apply that theme
        if (settings.themeId) {
            const themeObj = getThemeById(settings.themeId);
            if (themeObj) {
                setCurrentThemeId(settings.themeId);
                // Sync mode with theme's mode property
                if (themeObj.mode) {
                    setModeState(themeObj.mode);
                }
            }
        }
    }, []);

    return (
        <ThemeContext.Provider value={{
            mode,
            toggleMode,
            setMode,
            currentThemeId,
            setThemeId,
            applyTheme
        }}>
            {children}
        </ThemeContext.Provider>
    );
};

export const useTheme = () => {
    const context = useContext(ThemeContext);
    if (!context) throw new Error('useTheme must be used within ThemeProvider');
    return context;
};
