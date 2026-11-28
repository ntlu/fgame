import { UIState } from './UIState.js';
import { GodotBridgeRenderer } from './GodotBridgeRenderer.js';
import { TurnEngine } from '/shared/TurnEngine.js';
import { NetworkManager } from './network.js';
import { AuthManager } from './AuthManager.js';
import { OfflineGameStore } from './OfflineGameStore.js';
import { AIPlayer } from './AIPlayer.js';

let currentGameState = null;
let turnEngine = null;
let renderer = null;
let network = null;
let offlineStore = null;
let aiPlayers = [];
let godotStarted = false;

async function bootGodotEngine() {
    if (godotStarted) return;
    godotStarted = true;

    const statusEl = document.getElementById('godot-status');
    const canvasEl = document.getElementById('canvas');

    try {
        const checkResp = await fetch('./godot/index.js', { method: 'HEAD' });
        if (!checkResp.ok) {
            throw new Error('Chưa tìm thấy bản export Godot Web tại client/godot/index.js');
        }

        await new Promise((resolve, reject) => {
            const script = document.createElement('script');
            script.src = './godot/index.js';
            script.onload = resolve;
            script.onerror = () => reject(new Error('Không thể tải ./godot/index.js'));
            document.body.appendChild(script);
        });

        if (typeof window.Engine !== 'function') {
            throw new Error('Godot Engine loader không hợp lệ.');
        }

        const engine = new window.Engine({
            canvas: canvasEl,
            executable: './godot/index',
            mainPack: 'index.pck',
            canvasResizePolicy: 2,
            focusCanvas: true
        });

        await Promise.all([
            engine.init('./godot/index'),
            engine.preloadFile('./godot/index.pck', 'index.pck')
        ]);
        await engine.start({
            args: ['--main-pack', 'index.pck']
        });
        if (statusEl) statusEl.style.display = 'none';
    } catch (err) {
        console.warn('[GodotBoot]', err);
        if (statusEl) {
            statusEl.innerHTML = `
                <div style="max-width:520px;margin:auto;background:rgba(15,23,42,0.92);border:1px solid #475569;border-radius:12px;padding:24px;color:#e2e8f0;text-align:left;line-height:1.6;">
                    <h3 style="margin-top:0;color:#fbbf24;">Chưa có bản Export Godot Web</h3>
                    <p>${err.message}</p>
                    <p style="margin-bottom:0;font-size:14px;color:#94a3b8;">
                        Hãy mở thư mục <code>godot-client/</code> bằng <strong>Godot 4.3+</strong>, chọn
                        <strong>Project → Export → Web</strong> (tắt <em>Thread Support</em>) và export ra
                        <code>client/godot/index.html</code>.
                    </p>
                </div>
            `;
        }
    }
}

function init() {
    const loginScreen = document.getElementById('login-screen');
    const modeScreen = document.getElementById('mode-screen');
    const gameScreen = document.getElementById('game-screen');

    function showScreen(screenId) {
        loginScreen.style.display = 'none';
        modeScreen.style.display = 'none';
        gameScreen.style.display = 'none';
        document.body.classList.remove('sidebar-open');

        const target = document.getElementById(screenId);
        if (target) {
            target.style.display = screenId === 'game-screen' ? 'block' : '';
        }

        const leaveBtn = document.getElementById('leave-game-btn');
        if (leaveBtn) {
            leaveBtn.style.display = screenId === 'game-screen' ? 'block' : 'none';
        }
    }

    const currentUser = AuthManager.getCurrentUser();
    if (currentUser) {
        setupModeScreen(currentUser);
        showScreen('mode-screen');
    } else {
        showScreen('login-screen');
    }

    const loginBtn = document.getElementById('login-submit-btn');
    const accessInput = document.getElementById('access-code-input');
    const loginError = document.getElementById('login-error');

    function handleLogin() {
        const code = accessInput.value.trim();
        const user = AuthManager.login(code);
        if (user) {
            loginError.style.display = 'none';
            setupModeScreen(user);
            showScreen('mode-screen');
        } else {
            loginError.style.display = 'block';
        }
    }

    if (loginBtn) loginBtn.addEventListener('click', handleLogin);
    if (accessInput) accessInput.addEventListener('keypress', (e) => {
        if (e.key === 'Enter') handleLogin();
    });

    function setupModeScreen(user) {
        const greeting = document.getElementById('greeting-username');
        if (greeting) greeting.textContent = user.username;

        const userInfoPanel = document.getElementById('user-info-panel');
        const currUserEl = document.getElementById('current-username');
        if (currUserEl) currUserEl.textContent = user.username;
        if (userInfoPanel) userInfoPanel.style.display = 'flex';
    }

    const bindMode = (elId, mode, isOnline) => {
        const el = document.getElementById(elId);
        if (!el) return;
        el.addEventListener('click', () => {
            const user = AuthManager.getCurrentUser();
            if (!user) return;
            showScreen('game-screen');
            bootGodotEngine();
            if (isOnline) {
                startGameClient(user, mode);
            } else {
                startOfflineGame(user, mode);
            }
        });
    };

    bindMode('mode-online-4', 'ONLINE_4', true);
    bindMode('mode-online-2', 'ONLINE_2', true);
    bindMode('mode-offline-4', 'OFFLINE_4', false);
    bindMode('mode-offline-2', 'OFFLINE_2', false);

    const logoutBtn = document.getElementById('logout-btn');
    const modeLogoutBtn = document.getElementById('mode-logout-btn');
    const handleLogout = () => {
        AuthManager.logout();
        if (network) network.socket.disconnect();
        window.location.reload();
    };
    if (logoutBtn) logoutBtn.addEventListener('click', handleLogout);
    if (modeLogoutBtn) modeLogoutBtn.addEventListener('click', handleLogout);

    const sidebarToggle = document.getElementById('sidebar-toggle');
    if (sidebarToggle) {
        sidebarToggle.addEventListener('click', () => {
            document.body.classList.toggle('sidebar-open');
        });
    }

    const leaveBtn = document.getElementById('leave-game-btn');
    if (leaveBtn) {
        leaveBtn.addEventListener('click', () => {
            if (network && network.socket) {
                network.socket.disconnect();
            }
            window.location.reload();
        });
    }
}

function startGameClient(user, mode = 'ONLINE_4') {
    if (network) return;
    const uiState = new UIState();

    network = new NetworkManager((serverState) => {
        currentGameState = structuredClone(serverState);
        window.currentGameState = currentGameState;

        if (!turnEngine) {
            turnEngine = new TurnEngine(currentGameState);
        } else {
            turnEngine.gameState = currentGameState;
        }

        if (!renderer) {
            renderer = new GodotBridgeRenderer(currentGameState, uiState, turnEngine, network);
        }

        uiState.clearSelection();
        renderer.animateAndRender(currentGameState);
    });

    network.connect(user.username, mode);
}

class OfflineNetworkMock {
    constructor() {
        this.localPlayerIndex = 0;
        this.socket = {
            emit: (event, data) => {
                if (event === 'playTurn') {
                    offlineStore.processTurn(0, data.selectedHandCardId, data.selectedTableCardId);
                } else if (event === 'resetGame') {
                    offlineStore.resetGame();
                }
            }
        };
    }
}

function startOfflineGame(user, mode = 'OFFLINE_2') {
    if (offlineStore) return;
    const uiState = new UIState();

    offlineStore = new OfflineGameStore((localState) => {
        currentGameState = structuredClone(localState);
        window.currentGameState = currentGameState;

        if (!turnEngine) {
            turnEngine = new TurnEngine(currentGameState);
        } else {
            turnEngine.gameState = currentGameState;
        }

        if (!renderer) {
            const mockNetwork = new OfflineNetworkMock();
            renderer = new GodotBridgeRenderer(currentGameState, uiState, turnEngine, mockNetwork);
        }

        uiState.clearSelection();
        renderer.animateAndRender(currentGameState);

        if (aiPlayers.length > 0) {
            aiPlayers.forEach(ai => ai.onStateUpdate(currentGameState));
        }
    }, mode);

    offlineStore.setUserName(user.username);

    const onlineDetails = document.getElementById('online-details');
    const offlineDetails = document.getElementById('offline-details');
    if (onlineDetails) onlineDetails.style.display = 'none';
    if (offlineDetails) {
        offlineDetails.style.display = 'block';
        const offlineUser = document.getElementById('offline-user');
        if (offlineUser) offlineUser.textContent = user.username;
    }

    const modeConfig = offlineStore.gameState.modeConfig;
    for (let i = 1; i < modeConfig.players; i++) {
        aiPlayers.push(new AIPlayer(offlineStore, i));
    }

    offlineStore.broadcastState();
}

window.isServerAuthoritative = function () {
    return true;
};

init();
