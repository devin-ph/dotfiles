pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Polkit

// Native Polkit Authentication Agent (S22, DESIGN.md §6.4): replaces external hyprpolkitagent
// so privileged authentication prompts share the desktop's Semantic palette, Polarity, Washi
// material, and Quiet Botanical typography. Drawn by PolkitWindow (layer q0-polkit).
Singleton {
    id: root
    readonly property bool registered: agent.isRegistered
    readonly property bool active: agent.isActive && !!agent.flow
    readonly property var flow: agent.flow
    readonly property string message: flow ? flow.message : ""
    readonly property string iconName: flow ? flow.iconName : ""
    readonly property string actionId: flow ? flow.actionId : ""
    readonly property bool isPassword: flow ? !flow.responseVisible : true
    readonly property string inputPrompt: flow && flow.inputPrompt ? flow.inputPrompt : "Password"
    readonly property bool responseRequired: flow ? flow.isResponseRequired : false

    property bool submitting: false
    property bool failed: false
    property string errorMessage: ""

    signal authFailed()

    function submit(response: string): void {
        if (!flow || submitting) return;
        submitting = true;
        failed = false;
        errorMessage = "";
        flow.submit(response);
    }

    function cancel(): void {
        if (flow) flow.cancelAuthenticationRequest();
        submitting = false;
        failed = false;
        errorMessage = "";
    }

    PolkitAgent {
        id: agent
        onAuthenticationRequestStarted: {
            root.submitting = false;
            root.failed = false;
            root.errorMessage = "";
        }
        onIsActiveChanged: {
            if (!isActive) {
                root.submitting = false;
                root.failed = false;
                root.errorMessage = "";
            }
        }
    }

    Connections {
        target: agent.flow
        ignoreUnknownSignals: true
        function onIsResponseRequiredChanged(): void {
            if (agent.flow && agent.flow.isResponseRequired) root.submitting = false;
        }
        function onSupplementaryMessageChanged(): void {
            if (agent.flow && agent.flow.supplementaryIsError && agent.flow.supplementaryMessage.length) {
                root.errorMessage = agent.flow.supplementaryMessage;
                root.failed = true;
                root.submitting = false;
            }
        }
        function onAuthenticationFailed(): void {
            root.submitting = false;
            root.failed = true;
            root.errorMessage = (agent.flow && agent.flow.supplementaryMessage && agent.flow.supplementaryMessage.length)
                ? agent.flow.supplementaryMessage
                : "Authentication failed. Please try again.";
            root.authFailed();
        }
        function onAuthenticationSucceeded(): void {
            root.submitting = false;
            root.failed = false;
            root.errorMessage = "";
        }
        function onAuthenticationRequestCancelled(): void {
            root.submitting = false;
            root.failed = false;
            root.errorMessage = "";
        }
    }

    IpcHandler {
        target: "polkit"
        function inspect(): string {
            return JSON.stringify({
                registered: root.registered,
                active: root.active,
                message: root.message,
                actionId: root.actionId,
                isPassword: root.isPassword,
                inputPrompt: root.inputPrompt,
                submitting: root.submitting,
                failed: root.failed,
                errorMessage: root.errorMessage
            });
        }
    }
}
