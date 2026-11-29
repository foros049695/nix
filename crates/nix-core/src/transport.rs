use serde::{Deserialize, Serialize};

/// Cryptographic Transport Protocol Mode
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum TransportMode {
    /// Tor Onion v3 Hidden Service (End-to-end circuit, no clear-net leak)
    TorOnionV3,
    /// Strict Off-Grid: Bluetooth Low Energy (BLE) Mesh
    BleMesh,
    /// Strict Off-Grid: Long-Range (LoRa) 915MHz/868MHz Radio Packet Mesh
    LoRaRadio,
    /// Air-Gapped Local Loopback
    LocalLoopback,
}

impl Default for TransportMode {
    fn default() -> Self {
        TransportMode::TorOnionV3
    }
}

impl TransportMode {
    pub fn is_off_grid(&self) -> bool {
        matches!(self, TransportMode::BleMesh | TransportMode::LoRaRadio)
    }

    pub fn label(&self) -> &'static str {
        match self {
            TransportMode::TorOnionV3 => "TOR ONION V3 [FAIL-CLOSED]",
            TransportMode::BleMesh => "BLE MESH [AIR-GAPPED]",
            TransportMode::LoRaRadio => "LORA RADIO [OFF-GRID]",
            TransportMode::LocalLoopback => "LOCAL LOOPBACK",
        }
    }
}
