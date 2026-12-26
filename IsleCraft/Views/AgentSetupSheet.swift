import SwiftUI

/// Modal sheet to configure a seat's optional LLM AI Agent (Gemini / OpenAI / Claude / Custom OpenAI-compatible API).
public struct AgentSetupSheet: View {
    @Binding public var seat: SeatConfiguration
    public let language: AppLanguage
    @Environment(\.dismiss) private var dismiss

    @State private var apiKeyInput: String = ""
    @State private var hasStoredKey: Bool = false
    @State private var isTesting: Bool = false
    @State private var testStatusMessage: String? = nil
    @State private var testSucceeded: Bool = false

    public init(seat: Binding<SeatConfiguration>, language: AppLanguage) {
        self._seat = seat
        self.language = language
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        Text(seat.persona.avatar)
                            .font(.largeTitle)
                        VStack(alignment: .leading, spacing: 4) {
                            TextField(language.t("Agent 名称", "Agent Name"), text: $seat.name)
                                .font(.headline)
                            Text(language.t("支持自然语言交易谈判与思考过程展示；无网或未配置时自动无缝回退本地策略引擎。",
                                            "Supports natural-language trade diplomacy & live reasoning; falls back seamlessly to local Strategy AI if offline."))
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section(header: Text(language.t("大模型提供商与接口", "LLM Provider & Endpoint"))) {
                    Picker(language.t("服务商", "Provider"), selection: $seat.llmConfig.provider) {
                        ForEach(LLMProvider.allCases) { provider in
                            Text(provider.displayName).tag(provider)
                        }
                    }
                    .onChange(of: seat.llmConfig.provider) { newProvider in
                        seat.llmConfig.modelName = newProvider.defaultModel
                        seat.llmConfig.baseURL = newProvider.defaultBaseURL
                        testStatusMessage = nil
                    }

                    HStack {
                        Text(language.t("模型 ID", "Model"))
                            .foregroundColor(.secondary)
                        TextField("gemini-2.5-flash", text: $seat.llmConfig.modelName)
                            .multilineTextAlignment(.trailing)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }

                    HStack {
                        Text("Base URL")
                            .foregroundColor(.secondary)
                        TextField("https://...", text: $seat.llmConfig.baseURL)
                            .multilineTextAlignment(.trailing)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(language.t("API Key（本地钥匙串加密保存）", "API Key (Saved in Local Keychain)"))
                                .font(.subheadline)
                            Spacer()
                            if hasStoredKey {
                                Text(language.t("已保存 ✓", "Saved ✓"))
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(IsleTheme.emeraldAccent)
                            }
                        }
                        SecureField(
                            seat.llmConfig.provider == .customOpenAI
                                ? language.t("本地 Ollama 可留空", "Optional for local Ollama")
                                : language.t("粘贴你的 API Key...", "Paste your API key..."),
                            text: $apiKeyInput
                        )
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                        if hasStoredKey {
                            Button(role: .destructive) {
                                KeychainStore.delete(account: seat.llmConfig.keychainAccountID)
                                apiKeyInput = ""
                                hasStoredKey = false
                            } label: {
                                Text(language.t("清除已保存的 Key", "Clear Saved Key"))
                                    .font(.caption)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(language.t("创造力 Temperature", "Temperature"))
                            Spacer()
                            Text(String(format: "%.2f", seat.llmConfig.temperature))
                                .monospacedDigit()
                                .foregroundColor(.secondary)
                        }
                        Slider(value: $seat.llmConfig.temperature, in: 0.0...1.0, step: 0.05)
                    }
                }

                Section(header: Text(language.t("性格与策略提示词", "Persona & Strategy Prompt"))) {
                    Picker(language.t("快速套用角色模板", "Persona Preset"), selection: $seat.persona) {
                        ForEach(AIPersona.allCases) { p in
                            Text("\(p.avatar) \(p.defaultName(language))").tag(p)
                        }
                    }
                    .onChange(of: seat.persona) { newPersona in
                        seat.llmConfig.customPrompt = newPersona.defaultLLMSystemPrompt
                    }

                    TextEditor(text: $seat.llmConfig.customPrompt)
                        .frame(minHeight: 95)
                        .font(.callout)
                }

                Section {
                    Button {
                        runConnectionTest()
                    } label: {
                        HStack {
                            if isTesting {
                                ProgressView()
                                    .padding(.trailing, 4)
                            } else {
                                Image(systemName: "bolt.horizontal.circle.fill")
                            }
                            Text(isTesting
                                 ? language.t("正在测试连接...", "Testing connection...")
                                 : language.t("保存并测试 Agent 连接", "Save & Test Agent Connection"))
                        }
                    }
                    .disabled(isTesting)

                    if let status = testStatusMessage {
                        Text(status)
                            .font(.caption)
                            .foregroundColor(testSucceeded ? IsleTheme.emeraldAccent : IsleTheme.crimsonAccent)
                    }
                }
            }
            .navigationTitle(language.t("配置 LLM AI Agent", "Configure LLM Agent"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language.t("取消", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(language.t("完成", "Done")) {
                        persistAPIKeyIfEntered()
                        seat.controller = .llmAgent
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .onAppear {
            hasStoredKey = KeychainStore.hasKey(account: seat.llmConfig.keychainAccountID)
            if seat.llmConfig.customPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                seat.llmConfig.customPrompt = seat.persona.defaultLLMSystemPrompt
            }
        }
    }

    private func persistAPIKeyIfEntered() {
        let trimmed = apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            KeychainStore.save(key: trimmed, account: seat.llmConfig.keychainAccountID)
            hasStoredKey = true
        }
    }

    private func runConnectionTest() {
        persistAPIKeyIfEntered()
        let keyToUse = KeychainStore.load(account: seat.llmConfig.keychainAccountID) ?? ""
        isTesting = true
        testStatusMessage = nil

        let cfg = seat.llmConfig
        Task {
            do {
                let reply = try await LLMAgentClient.testConnection(config: cfg, apiKey: keyToUse)
                await MainActor.run {
                    isTesting = false
                    testSucceeded = true
                    testStatusMessage = language.t("连接成功！回复：\(reply.prefix(100))", "Connected! Reply: \(reply.prefix(100))")
                }
            } catch {
                await MainActor.run {
                    isTesting = false
                    testSucceeded = false
                    testStatusMessage = language.t("连接失败：\(error.localizedDescription)", "Connection failed: \(error.localizedDescription)")
                }
            }
        }
    }
}
