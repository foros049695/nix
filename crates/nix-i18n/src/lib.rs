use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "kebab-case")]
pub enum Locale {
    En,
    PtBr,
    Fr,
    It,
    Es,
}

impl Default for Locale {
    fn default() -> Self {
        Locale::En
    }
}

impl Locale {
    pub fn parse(s: &str) -> Self {
        match s.to_lowercase().replace('_', "-").as_str() {
            "pt" | "pt-br" => Locale::PtBr,
            "fr" | "fr-fr" => Locale::Fr,
            "it" | "it-it" => Locale::It,
            "es" | "es-es" => Locale::Es,
            _ => Locale::En,
        }
    }

    pub fn code(&self) -> &'static str {
        match self {
            Locale::En => "en",
            Locale::PtBr => "pt-BR",
            Locale::Fr => "fr",
            Locale::It => "it",
            Locale::Es => "es",
        }
    }

    pub fn name(&self) -> &'static str {
        match self {
            Locale::En => "English",
            Locale::PtBr => "Português (Brasil)",
            Locale::Fr => "Français",
            Locale::It => "Italiano",
            Locale::Es => "Español",
        }
    }

    pub fn app_tagline(&self) -> &'static str {
        match self {
            Locale::En => "Sovereign Local-First Ecosystem · Zero Telemetry",
            Locale::PtBr => "Ecossistema Soberano Local-First · Zero Telemetria",
            Locale::Fr => "Écosystème Souverain Local-First · Zéro Télémétrie",
            Locale::It => "Ecosistema Sovrano Local-First · Zero Telemetria",
            Locale::Es => "Ecosistema Soberano Local-First · Cero Telemetría",
        }
    }

    pub fn workspace_title(&self, index: usize) -> &'static str {
        match (self, index) {
            (Locale::En, 1) => "01 Home",
            (Locale::En, 2) => "02 Chats",
            (Locale::En, 3) => "03 Groups",
            (Locale::En, 4) => "04 Library",
            (Locale::En, 5) => "05 Media",
            (Locale::En, 6) => "06 Downloads",
            (Locale::En, 7) => "07 Archive",
            (Locale::En, 8) => "08 Crypto",
            (Locale::En, 9) => "09 Off-grid",
            (Locale::En, 10) => "10 Settings",

            (Locale::PtBr, 1) => "01 Início",
            (Locale::PtBr, 2) => "02 Conversas",
            (Locale::PtBr, 3) => "03 Grupos",
            (Locale::PtBr, 4) => "04 Biblioteca",
            (Locale::PtBr, 5) => "05 Mídia",
            (Locale::PtBr, 6) => "06 Downloads",
            (Locale::PtBr, 7) => "07 Arquivo",
            (Locale::PtBr, 8) => "08 Cripto",
            (Locale::PtBr, 9) => "09 Sem Rede",
            (Locale::PtBr, 10) => "10 Configurações",

            (Locale::Fr, 1) => "01 Accueil",
            (Locale::Fr, 2) => "02 Messages",
            (Locale::Fr, 3) => "03 Groupes",
            (Locale::Fr, 4) => "04 Bibliothèque",
            (Locale::Fr, 5) => "05 Médias",
            (Locale::Fr, 6) => "06 Téléchargements",
            (Locale::Fr, 7) => "07 Archives",
            (Locale::Fr, 8) => "08 Crypto",
            (Locale::Fr, 9) => "09 Hors-réseau",
            (Locale::Fr, 10) => "10 Paramètres",

            (Locale::It, 1) => "01 Inizio",
            (Locale::It, 2) => "02 Messaggi",
            (Locale::It, 3) => "03 Gruppi",
            (Locale::It, 4) => "04 Biblioteca",
            (Locale::It, 5) => "05 Media",
            (Locale::It, 6) => "06 Download",
            (Locale::It, 7) => "07 Archivio",
            (Locale::It, 8) => "08 Cripto",
            (Locale::It, 9) => "09 Fuori rete",
            (Locale::It, 10) => "10 Impostazioni",

            (Locale::Es, 1) => "01 Inicio",
            (Locale::Es, 2) => "02 Mensajes",
            (Locale::Es, 3) => "03 Grupos",
            (Locale::Es, 4) => "04 Biblioteca",
            (Locale::Es, 5) => "05 Medios",
            (Locale::Es, 6) => "06 Descargas",
            (Locale::Es, 7) => "07 Archivo",
            (Locale::Es, 8) => "08 Cripto",
            (Locale::Es, 9) => "09 Fuera de línea",
            (Locale::Es, 10) => "10 Ajustes",

            _ => "Workspace",
        }
    }

    pub fn status_online(&self) -> &'static str {
        match self {
            Locale::En => "ONLINE",
            Locale::PtBr => "CONECTADO",
            Locale::Fr => "EN LIGNE",
            Locale::It => "IN LINEA",
            Locale::Es => "EN LÍNEA",
        }
    }

    pub fn status_offgrid(&self) -> &'static str {
        match self {
            Locale::En => "OFF-GRID MESH",
            Locale::PtBr => "MODO SEM REDE",
            Locale::Fr => "HORS-RÉSEAU",
            Locale::It => "FUORI RETE",
            Locale::Es => "FUERA DE LÍNEA",
        }
    }

    pub fn search_placeholder(&self) -> &'static str {
        match self {
            Locale::En => "Search, jump to workspace or type magnet / command...",
            Locale::PtBr => "Pesquisar, saltar para espaço ou digitar comando / magnet...",
            Locale::Fr => "Rechercher, aller à l'espace ou saisir une commande...",
            Locale::It => "Cerca, passa allo spazio o inserisci un comando...",
            Locale::Es => "Buscar, ir al espacio o introducir un comando...",
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_locale_parsing() {
        assert_eq!(Locale::parse("pt-br"), Locale::PtBr);
        assert_eq!(Locale::parse("pt_BR"), Locale::PtBr);
        assert_eq!(Locale::parse("FR"), Locale::Fr);
        assert_eq!(Locale::parse("es"), Locale::Es);
        assert_eq!(Locale::parse("unknown"), Locale::En);
    }
}
