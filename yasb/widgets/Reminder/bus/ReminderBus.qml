pragma Singleton
import QtQml

// Shared across every Reminder instance because all bars live in one QQmlEngine.
// Owns the single in-memory copy of the store, coalesces writes with a short
// debounce, and notifies every instance through Qt property bindings.
QtObject {
    id: store

    // Live instances in this QQmlEngine; the first one owns the check timer.
    // Screen count is not a reliable proxy: one screen can host several bars.
    property var instances: []
    readonly property string leaderId: instances.length > 0 ? instances[0] : ""

    // Single source of truth for all Reminder instances.
    property var reminders: []
    property var trash: []
    property var fired: ({})
    property var snoozes: []
    property var unhandled: ({})
    property bool muted: false

    // Runtime-only alert state shared by every screen: the pending alerts and a
    // sequence number bumped on each new trigger so every screen pops up once.
    property var alertItems: []
    property int alertSeq: 0

    property string storeFile: ""
    property string storeRawCache: ""
    property bool storeLoaded: false
    property bool dirty: false
    property int saveDebounceMs: 300
    property var saveTimer: null
    // Injected by Reminder.qml, where FileStore is in scope.
    property var io: null

    function ensureTimer() {
        if (saveTimer === null) {
            saveTimer = Qt.createQmlObject(
                "import QtQml; Timer { repeat: false }", store, "ReminderBusSaveTimer")
            saveTimer.triggered.connect(function() { store.flush() })
        }
        saveTimer.interval = Math.max(0, saveDebounceMs)
    }

    function join(id: string) {
        if (instances.indexOf(id) < 0)
            instances = instances.concat([id])
    }

    function leave(id: string) {
        instances = instances.filter(other => other !== id)
    }

    // Returns {raw, exists} when the file needs loading, or null when the
    // shared in-memory state is already up to date.
    function loadRaw(file: string): var {
        storeFile = file
        if (io === null) {
            console.warn("Reminder: store IO is not ready")
            return null
        }
        const exists = io.exists(file)
        const raw = exists ? (io.read(file) || "") : ""
        if (storeLoaded && raw === storeRawCache)
            return null
        storeRawCache = raw
        storeLoaded = true
        return { raw: raw, exists: exists }
    }

    // Applies a state mutation and schedules a coalesced write.
    // The mutator receives the singleton and can return false to skip saving.
    function update(mutator: var): bool {
        const changed = mutator(store) !== false
        if (changed) requestSave()
        return changed
    }

    function requestSave() {
        dirty = true
        if (saveDebounceMs <= 0) flush()
        else {
            ensureTimer()
            saveTimer.restart()
        }
    }

    function flush() {
        dirty = false
        if (saveTimer !== null) saveTimer.stop()
        if (storeFile === "") return
        const raw = JSON.stringify({
            reminders: reminders,
            trash: trash,
            fired: fired,
            snoozes: snoozes,
            unhandled: unhandled,
            muted: muted
        }, null, 2)
        if (raw === storeRawCache) return
        if (io === null || !io.write(storeFile, raw)) {
            console.warn("Reminder: cannot write", storeFile)
            dirty = true
            return
        }
        storeRawCache = raw
    }
}
