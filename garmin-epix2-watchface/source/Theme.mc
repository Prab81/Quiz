import Toybox.Lang;

//! Six premium dial themes. Colors are tuned for AMOLED (true-black
//! background, saturated but not garish accents) so contrast stays high
//! in direct sunlight and power draw stays low on the always-on display.
module Theme {

    enum {
        ONYX = 0,
        ROSE_GOLD = 1,
        SAPPHIRE = 2,
        TITANIUM = 3,
        EMERALD = 4,
        CARBON = 5
    }

    function accentColor(themeId as Number) as Number {
        switch (themeId) {
            case ROSE_GOLD: return 0xE8A87C;
            case SAPPHIRE:  return 0x3DA5FF;
            case TITANIUM:  return 0xC9D2DB;
            case EMERALD:   return 0x2ECC71;
            case CARBON:    return 0xFF3B30;
            default:        return 0xD4AF37; // Onyx & Gold
        }
    }

    function secondaryColor(themeId as Number) as Number {
        switch (themeId) {
            case ROSE_GOLD: return 0x8C5A3C;
            case SAPPHIRE:  return 0x1B5E8C;
            case TITANIUM:  return 0x6E7B87;
            case EMERALD:   return 0x1B7A43;
            case CARBON:    return 0x8C1F1A;
            default:        return 0x7A6423;
        }
    }

    //! Base tint used to shade the sunburst dial before it fades to black.
    function dialTintColor(themeId as Number) as Number {
        switch (themeId) {
            case ROSE_GOLD: return 0x2A1A12;
            case SAPPHIRE:  return 0x08182A;
            case TITANIUM:  return 0x1A1E22;
            case EMERALD:   return 0x0A2216;
            case CARBON:    return 0x220C0A;
            default:        return 0x201808;
        }
    }

    function themeName(themeId as Number) as String {
        switch (themeId) {
            case ROSE_GOLD: return "ROSE GOLD";
            case SAPPHIRE:  return "SAPPHIRE";
            case TITANIUM:  return "TITANIUM";
            case EMERALD:   return "EMERALD";
            case CARBON:    return "CARBON";
            default:        return "ONYX";
        }
    }
}
