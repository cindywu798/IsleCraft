import SwiftUI

public struct RulesGuideSheet: View {
    public let language: AppLanguage
    @Environment(\.dismiss) private var dismiss

    public init(language: AppLanguage) {
        self.language = language
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    sectionCard(
                        title: language.t("🏆 胜利目标", "🏆 Objective"),
                        bodyText: language.t(
                            "率先在自己回合内达到目标胜利点（默认 10 VP）的玩家获胜。据点 1 分、城堡 2 分、最长连续商道（≥5 条）+2 分、最大卫队（≥3 名巡岛卫兵）+2 分，进步卡中的海岛丰碑亦提供隐藏 +1 分。",
                            "First player to reach the target Victory Points (default 10 VP) on their turn wins! Outpost = 1 VP, Citadel = 2 VP, Longest Trade Route (≥5 roads) = +2 VP, Largest Guard (≥3 Guard cards) = +2 VP, plus hidden Monument VP cards."
                        )
                    )

                    // Building Costs Card
                    VStack(alignment: .leading, spacing: 10) {
                        Text(language.t("🔨 建造与购卡成本", "🔨 Building & Card Costs"))
                            .font(.system(.headline, design: .serif).weight(.bold))
                            .foregroundColor(IsleTheme.inkDark)

                        costRow("🛤️", language.t("道路 (Road)", "Road"), "🌲 + 🧱", language.t("扩张领地，≥5 条争夺最长商道 (+2 分)", "Connects territory; ≥5 claims Longest Route (+2 VP)"))
                        costRow("🏠", language.t("据点 (Outpost)", "Outpost"), "🌲 + 🧱 + 🐑 + 🌾", language.t("1 分，相邻顶点不能有其他建筑", "1 VP; must keep 2-edge distance from all buildings"))
                        costRow("🏰", language.t("城堡 (Citadel)", "Citadel"), "🌾×2 + ⛰️×3", language.t("升级己方据点，2 分且相邻资源产出翻倍", "Upgrades your Outpost to 2 VP & double yield"))
                        costRow("📜", language.t("进步卡 (Progress Card)", "Progress Card"), "🐑 + 🌾 + ⛰️", language.t("卫兵、丰碑、拓路令、丰年恩赐或商贸独占", "Guard, Monument, Road Charter, Harvest Bounty, or Trade Decree"))
                    }
                    .padding(16)
                    .parchmentPanel(cornerRadius: 16)

                    sectionCard(
                        title: language.t("🎲 回合与海盗规则", "🎲 Turns & Bandit (Rolling 7)"),
                        bodyText: language.t(
                            "1. 开局按蛇形顺序（1→2→3→4→4→3→2→1）各放 2 座据点与道路；第 2 座据点立即产出周围地形的初始资源。\n2. 每回合掷 2 颗骰子，数字匹配的地形为相邻据点产 1 张、城堡产 2 张对应资源。\n3. 掷出 7 点时，手牌超过 7 张的玩家须弃掉一半；当前玩家将海盗移到任意其他地块封锁其产出，并随机抽取相邻一名对手 1 张资源牌。",
                            "1. Setup uses snake order (1→2→3→4→4→3→2→1) placing 2 Outposts & 2 Roads; your 2nd Outpost grants starting resources.\n2. Roll 2d6 each turn: matching hexes yield 1 card per Outpost and 2 per Citadel.\n3. On a 7, players with >7 cards discard half; the active player moves the Bandit to block another hex and steals 1 random card from an adjacent rival."
                        )
                    )

                    sectionCard(
                        title: language.t("🤖 本地策略 AI 与 LLM Agent 玩法", "🤖 Strategy AI & Custom LLM Agents"),
                        bodyText: language.t(
                            "• 开箱即玩：6 位不同性格的离线策略 AI（拓路男爵、港口外交家、城堡学者、海岛枭雄等），会主动提出交易、接受或反报价，并可展开查看每一步思考。\n• 接入大模型 Agent：在大厅将任意席位切换为「大模型 Agent」，支持 Google Gemini、OpenAI、Claude 或局域网 Ollama，API Key 仅加密保存在本机钥匙串中。交易时你可以写自然语言话术和 Agent 砍价；断网时自动无缝回退本地策略引擎。",
                            "• Built-in Strategy AI: 6 distinct offline personas negotiate, counter-offer, and display reasoning.\n• Bring Your Own LLM Agent: Switch any seat in the Lobby to 'LLM Agent' to connect Gemini, OpenAI, Claude, or local Ollama. API keys stay encrypted in your iPad's Keychain, and any network issue gracefully falls back to the built-in Strategy AI."
                        )
                    )
                }
                .padding()
            }
            .background(IsleTheme.oceanDeep.ignoresSafeArea())
            .navigationTitle(language.t("IsleCraft 规则图鉴", "IsleCraft Rules & Guide"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(language.t("明白了", "Got It")) { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private func sectionCard(title: String, bodyText: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(.headline, design: .serif).weight(.bold))
                .foregroundColor(IsleTheme.inkDark)
            Text(bodyText)
                .font(.subheadline)
                .foregroundColor(IsleTheme.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .parchmentPanel(cornerRadius: 16)
    }

    private func costRow(_ icon: String, _ name: String, _ cost: String, _ note: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(icon).font(.title3)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(name).font(.subheadline.weight(.bold)).foregroundColor(IsleTheme.inkDark)
                    Spacer()
                    Text(cost).font(.caption.weight(.bold))
                }
                Text(note).font(.caption).foregroundColor(IsleTheme.inkMuted)
            }
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 8).fill(IsleTheme.parchment))
    }
}
