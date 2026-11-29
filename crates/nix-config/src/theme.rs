use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ThemeMode {
    Violet,
    Amoled,
    Platinum,
    CrtGreen,
    Amber,
    Blue,
    Crimson,
    Rose,
}

impl Default for ThemeMode {
    fn default() -> Self {
        ThemeMode::Violet
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum WallpaperMode {
    None,
    MatrixRain,
    CyberGrid,
    DeepVoid,
    CrtScanlines,
    TranslucentTerminal,
}

impl Default for WallpaperMode {
    fn default() -> Self {
        WallpaperMode::CyberGrid
    }
}

impl WallpaperMode {
    pub const ALL: [WallpaperMode; 6] = [
        WallpaperMode::None,
        WallpaperMode::CyberGrid,
        WallpaperMode::MatrixRain,
        WallpaperMode::DeepVoid,
        WallpaperMode::CrtScanlines,
        WallpaperMode::TranslucentTerminal,
    ];

    pub fn label(&self) -> &'static str {
        match self {
            WallpaperMode::None => "None (Solid Theme)",
            WallpaperMode::CyberGrid => "Cyber Grid (Retro Synthwave)",
            WallpaperMode::MatrixRain => "Matrix Rain (Digital Glyphs)",
            WallpaperMode::DeepVoid => "Deep Void (Starfield Particles)",
            WallpaperMode::CrtScanlines => "CRT Scanlines (Phosphor Tube)",
            WallpaperMode::TranslucentTerminal => "Translucent Terminal (Alpha Pass-through)",
        }
    }

    pub fn next(&self) -> Self {
        match self {
            WallpaperMode::None => WallpaperMode::CyberGrid,
            WallpaperMode::CyberGrid => WallpaperMode::MatrixRain,
            WallpaperMode::MatrixRain => WallpaperMode::DeepVoid,
            WallpaperMode::DeepVoid => WallpaperMode::CrtScanlines,
            WallpaperMode::CrtScanlines => WallpaperMode::TranslucentTerminal,
            WallpaperMode::TranslucentTerminal => WallpaperMode::None,
        }
    }
}

/// Color specification in 24-bit RGB
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub struct ColorRgb {
    pub r: u8,
    pub g: u8,
    pub b: u8,
}

impl ColorRgb {
    pub const fn hex(hex: u32) -> Self {
        Self {
            r: ((hex >> 16) & 0xFF) as u8,
            g: ((hex >> 8) & 0xFF) as u8,
            b: (hex & 0xFF) as u8,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ThemePalette {
    pub mode: ThemeMode,
    pub background: ColorRgb,
    pub panel: ColorRgb,
    pub elevated: ColorRgb,
    pub border: ColorRgb,
    pub primary: ColorRgb,
    pub primary_focus: ColorRgb,
    pub text: ColorRgb,
    pub muted: ColorRgb,
    pub success: ColorRgb,
    pub warning: ColorRgb,
    pub error: ColorRgb,
}

impl ThemePalette {
    /// Section 6.1: Official NextGen Design Tokens
    pub fn violet() -> Self {
        Self {
            mode: ThemeMode::Violet,
            background: ColorRgb::hex(0x09070F),
            panel: ColorRgb::hex(0x13101C),
            elevated: ColorRgb::hex(0x1D1628),
            border: ColorRgb::hex(0x443158),
            primary: ColorRgb::hex(0xA786F5),
            primary_focus: ColorRgb::hex(0xC5AAFF),
            text: ColorRgb::hex(0xF0EBF7),
            muted: ColorRgb::hex(0x91879F),
            success: ColorRgb::hex(0x79D8A4),
            warning: ColorRgb::hex(0xEAC16A),
            error: ColorRgb::hex(0xF16A73),
        }
    }

    pub fn amoled() -> Self {
        Self {
            mode: ThemeMode::Amoled,
            background: ColorRgb::hex(0x000000),
            panel: ColorRgb::hex(0x0A0A0E),
            elevated: ColorRgb::hex(0x14141A),
            border: ColorRgb::hex(0x282833),
            primary: ColorRgb::hex(0xFFFFFF),
            primary_focus: ColorRgb::hex(0xE5E7EB),
            text: ColorRgb::hex(0xFFFFFF),
            muted: ColorRgb::hex(0xADADBE),
            success: ColorRgb::hex(0x79D8A4),
            warning: ColorRgb::hex(0xEAC16A),
            error: ColorRgb::hex(0xF16A73),
        }
    }

    pub fn crt_green() -> Self {
        Self {
            mode: ThemeMode::CrtGreen,
            background: ColorRgb::hex(0x06120B),
            panel: ColorRgb::hex(0x0C2216),
            elevated: ColorRgb::hex(0x133423),
            border: ColorRgb::hex(0x266143),
            primary: ColorRgb::hex(0x79D8A4),
            primary_focus: ColorRgb::hex(0x9EF0C0),
            text: ColorRgb::hex(0xDCFFE9),
            muted: ColorRgb::hex(0x69A380),
            success: ColorRgb::hex(0x79D8A4),
            warning: ColorRgb::hex(0xEAC16A),
            error: ColorRgb::hex(0xF16A73),
        }
    }

    pub fn amber() -> Self {
        Self {
            mode: ThemeMode::Amber,
            background: ColorRgb::hex(0x130D04),
            panel: ColorRgb::hex(0x241808),
            elevated: ColorRgb::hex(0x35240D),
            border: ColorRgb::hex(0x5F431B),
            primary: ColorRgb::hex(0xEAC16A),
            primary_focus: ColorRgb::hex(0xFDD88B),
            text: ColorRgb::hex(0xFFF3DB),
            muted: ColorRgb::hex(0xA88B52),
            success: ColorRgb::hex(0x79D8A4),
            warning: ColorRgb::hex(0xEAC16A),
            error: ColorRgb::hex(0xF16A73),
        }
    }

    pub fn resolve(mode: ThemeMode) -> Self {
        match mode {
            ThemeMode::Violet => Self::violet(),
            ThemeMode::Amoled => Self::amoled(),
            ThemeMode::CrtGreen => Self::crt_green(),
            ThemeMode::Amber => Self::amber(),
            _ => Self::violet(),
        }
    }
}
