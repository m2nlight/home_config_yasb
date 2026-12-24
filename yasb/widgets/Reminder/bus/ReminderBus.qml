pragma Singleton
import QtQuick

// Shared across every Reminder instance because all bars live in one QQmlEngine.
// Events are delivered in-process, so cross-instance sync needs no disk polling.
QtObject {
    // The user data file was saved; peers should reload it.
    signal dataSaved(string source)

    // A reminder fired; peers should show the alert window.
    signal alertFired(var items, string source)

    // The popup was acted on by the user: hide it, optionally clearing ids.
    // mode: "hide" | "ack" | "entry"
    signal alertDismissed(string mode, var ids, string source)
}
