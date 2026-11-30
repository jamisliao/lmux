import Foundation
import Testing
@testable import LmuxHooks

// @feature: agy-cli-support.feature
@Suite struct AgyStateTests {
    private func agyEvent(_ json: String) throws -> HookEvent {
        let line = HookClient.envelope(pane: "p1", payload: Array(json.utf8), sentNanos: 1, agent: .agy)!
        return try HookEvent.parse(line: Data(line))
    }

    // @scenario: Antigravity 多輪工具迴圈執行與正常結束的狀態轉換
    @Test func multiInvocationTurnPreservesTurnCountAndToolStream() throws {
        var agent = PaneAgent()
        #expect(agent.state == .idle)

        let pre0 = try agyEvent(#"{"hookEventName":"PreInvocation","conversationId":"c1","invocationNum":0}"#)
        agent.handle(pre0, focused: false)
        #expect(agent.state == .running)
        #expect(agent.toolStream.turnCount == 1)

        let preTool = try agyEvent(#"{"hookEventName":"PreToolUse","conversationId":"c1","toolCall":{"id":"t1","name":"run_command","args":{"CommandLine":"ls"}}}"#)
        agent.handle(preTool, focused: false)
        #expect(agent.toolStream.entries.count == 1)

        let postTool = try agyEvent(#"{"hookEventName":"PostToolUse","conversationId":"c1","toolCall":{"id":"t1","name":"run_command"}}"#)
        agent.handle(postTool, focused: false)

        let pre1 = try agyEvent(#"{"hookEventName":"PreInvocation","conversationId":"c1","invocationNum":1}"#)
        agent.handle(pre1, focused: false)
        #expect(agent.state == .running)
        #expect(agent.toolStream.turnCount == 1)
        #expect(agent.toolStream.entries.count == 1)

        let stop = try agyEvent(#"{"hookEventName":"Stop","conversationId":"c1","terminationReason":"NO_TOOL_CALL"}"#)
        let t = agent.handle(stop, focused: false)
        #expect(agent.state == .done)
        #expect(t.alert == .done(lastMessage: nil))
        #expect(t.notify == .done(lastMessage: nil))
    }

    // @scenario: Antigravity 提出問題或權限請求時顯示等待回應，作答後恢復進行中
    @Test func askQuestionAndAskPermissionTransitionNeedsInputAndResume() throws {
        var agent = PaneAgent()
        agent.handle(try agyEvent(#"{"hookEventName":"PreInvocation","conversationId":"c1","invocationNum":0}"#), focused: false)
        #expect(agent.state == .running)

        let askQ = try agyEvent(#"{"hookEventName":"PreToolUse","conversationId":"c1","toolCall":{"id":"q1","name":"ask_question","args":{"questions":[{"question":"Proceed?"}]}}}"#)
        let tQ = agent.handle(askQ, focused: false)
        #expect(agent.state == .needsInput(.question))
        #expect(tQ.alert == .needsInput(.question, message: nil))

        let postQ = try agyEvent(#"{"hookEventName":"PostToolUse","conversationId":"c1","toolCall":{"id":"q1","name":"ask_question"}}"#)
        agent.handle(postQ, focused: false)
        #expect(agent.state == .running)

        let askP = try agyEvent(#"{"hookEventName":"PreToolUse","conversationId":"c1","toolCall":{"id":"p1","name":"ask_permission","args":{}}}"#)
        let tP = agent.handle(askP, focused: false)
        #expect(agent.state == .needsInput(.permission))
        #expect(tP.alert == .needsInput(.permission, message: nil))

        let postP = try agyEvent(#"{"hookEventName":"PostToolUse","conversationId":"c1","toolCall":{"id":"p1","name":"ask_permission"}}"#)
        agent.handle(postP, focused: false)
        #expect(agent.state == .running)
    }

    // @scenario: Antigravity 因錯誤結束時顯示失敗，使用者中斷時靜默回到閒置
    @Test func errorAndUserCanceledStops() throws {
        var agent = PaneAgent()
        agent.handle(try agyEvent(#"{"hookEventName":"PreInvocation","conversationId":"c1","invocationNum":0}"#), focused: false)
        let errStop = try agyEvent(#"{"hookEventName":"Stop","conversationId":"c1","terminationReason":"ERROR"}"#)
        let tErr = agent.handle(errStop, focused: false)
        #expect(agent.state == .done)
        #expect(tErr.alert == .failed(errorType: nil))
        #expect(tErr.notify == .failed(errorType: nil))

        agent.handle(try agyEvent(#"{"hookEventName":"PreInvocation","conversationId":"c1","invocationNum":0}"#), focused: false)
        #expect(agent.state == .running)
        let cancelStop = try agyEvent(#"{"hookEventName":"Stop","conversationId":"c1","terminationReason":"USER_CANCELED"}"#)
        let tCancel = agent.handle(cancelStop, focused: false)
        #expect(agent.state == .idle)
        #expect(tCancel.alert == nil)
        #expect(tCancel.notify == nil)
    }

    // @scenario: Antigravity 多輪工具迴圈執行與正常結束的狀態轉換
    @Test func stopWithFullyIdleFalseKeepsRunningAndDelaysNotification() throws {
        var agent = PaneAgent()
        agent.handle(try agyEvent(#"{"hookEventName":"PreInvocation","conversationId":"c1","invocationNum":0}"#), focused: false)
        agent.handle(try agyEvent(#"{"hookEventName":"PreToolUse","conversationId":"c1","stepIdx":1,"toolCall":{"name":"run_command","args":{"CommandLine":"bg-job"}}}"#), focused: false)
        #expect(agent.state == .running)
        #expect(agent.toolStream.entries.count == 1)
        #expect(agent.toolStream.entries[0].status == .running)

        let partialStop = try agyEvent(#"{"hookEventName":"Stop","conversationId":"c1","terminationReason":"model_stop","fullyIdle":false}"#)
        let tMid = agent.handle(partialStop, focused: false)
        #expect(agent.state == .running)
        #expect(tMid.alert == nil)
        #expect(tMid.notify == nil)
        #expect(agent.toolStream.entries[0].status == .running)

        let finalStop = try agyEvent(#"{"hookEventName":"Stop","conversationId":"c1","terminationReason":"model_stop","fullyIdle":true}"#)
        let tEnd = agent.handle(finalStop, focused: false)
        #expect(agent.state == .done)
        #expect(tEnd.alert == .done(lastMessage: nil))
        #expect(tEnd.notify == .done(lastMessage: nil))
        #expect(agent.toolStream.entries[0].status == .succeeded)
    }
}
