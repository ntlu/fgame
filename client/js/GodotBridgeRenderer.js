import { RuleEngine } from '/shared/RuleEngine.js';

/**
 * Cầu nối giữa logic JS (NetworkManager / OfflineGameStore) và Godot Web Canvas.
 * Giữ nguyên interface animateAndRender(gameState) của Renderer cũ.
 */
export class GodotBridgeRenderer {
    constructor(gameState, uiState, turnEngine, network) {
        this.gameState = gameState;
        this.uiState = uiState;
        this.turnEngine = turnEngine;
        this.network = network;
        this.godotReady = false;
        this.latestJson = null;

        this.setupGlobalBridge();
    }

    setupGlobalBridge() {
        window.CaucaBridge = {
            onGodotReady: () => {
                this.godotReady = true;
                this.flushToGodot();
            },
            playTurn: (handCardId, tableCardId) => {
                if (!handCardId) return;
                const localPlayerIndex = this.network ? this.network.localPlayerIndex : 0;
                if (!this.gameState || this.gameState.currentPlayerIndex !== localPlayerIndex) {
                    return;
                }
                this.network.socket.emit('playTurn', {
                    selectedHandCardId: handCardId,
                    selectedTableCardId: tableCardId || null
                });
            },
            resetGame: () => {
                if (this.network && this.network.socket) {
                    this.network.socket.emit('resetGame');
                }
            },
            leaveGame: () => {
                if (this.network && this.network.socket && typeof this.network.socket.disconnect === 'function') {
                    this.network.socket.disconnect();
                }
                window.location.reload();
            },
            getLatestStateJson: () => {
                return this.latestJson || '';
            }
        };
    }

    buildCapturableMap(gameState, localPlayerIndex) {
        const map = {};
        if (!gameState || !gameState.players || localPlayerIndex === null || localPlayerIndex === undefined) {
            return map;
        }
        const localPlayer = gameState.players[localPlayerIndex];
        if (!localPlayer || !Array.isArray(localPlayer.hand)) {
            return map;
        }
        const tableCards = Array.isArray(gameState.tableCards) ? gameState.tableCards : [];
        for (const handCard of localPlayer.hand) {
            if (!handCard || !handCard.id) continue;
            const capturable = RuleEngine.findCapturableCards(handCard, tableCards);
            map[handCard.id] = capturable.map(c => c.id);
        }
        return map;
    }

    animateAndRender(newState) {
        this.gameState = newState;
        const localPlayerIndex = this.network ? this.network.localPlayerIndex : 0;
        const payload = {
            gameState: newState,
            localPlayerIndex: localPlayerIndex,
            capturableMap: this.buildCapturableMap(newState, localPlayerIndex)
        };
        this.latestJson = JSON.stringify(payload);
        this.flushToGodot();
    }

    render() {
        this.flushToGodot();
    }

    flushToGodot() {
        if (!this.godotReady || !this.latestJson) return;
        if (typeof window.godotReceiveState === 'function') {
            window.godotReceiveState(this.latestJson);
        }
    }
}
