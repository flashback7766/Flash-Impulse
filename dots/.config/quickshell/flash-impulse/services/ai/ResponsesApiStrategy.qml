import QtQuick
import qs.services
import "responses.js" as Responses

ApiStrategy {
    id: root
    property var stream
    readonly property OpenAiApiStrategy chat: OpenAiApiStrategy {}

    function buildEndpoint(model: AiModel): string { return model.endpoint }

    function buildRequestData(model: AiModel, messages, systemPrompt: string, temperature: real, tools: list<var>, filePath: string) {
        const base = chat.buildRequestData(model, messages, systemPrompt, temperature, tools, filePath)
        return Responses.toRequest(base)
    }

    function reset() { stream = Responses.newStream() }

    function apply(event, message) {
        if (event.reasoning) appendReasoning(message, event.reasoning, false)
        if (event.text) {
            endReasoning(message)
            message.rawContent += event.text
        }
        if (event.tokenUsage && event.tokenUsage.reasoningTokens)
            message.reasoningTokens = event.tokenUsage.reasoningTokens
        if (event.functionCall) {
            message.functionName = event.functionCall.name
            message.functionCall = event.functionCall
        }
        if (event.error) message.rawContent += (message.rawContent ? "\n\n" : "") + event.error
        return event
    }

    function parseResponseLine(line, message) {
        return apply(Responses.consume(stream, line), message)
    }

    function onRequestFinished(message) {
        if (Ai.aborted || !stream) return {}
        return apply(Responses.finishStream(stream), message)
    }
}
