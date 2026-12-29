# Redmine Due Date Protection Plugin 完整說明文件

## 項目概述

本插件限制誰可以修改已設定的到期日。授權名單以外的使用者，在編輯表單、批次編輯與 REST API 都無法變更或清空既有的到期日。
檢查在 Issue 儲存時進行；編輯表單的欄位鎖定與顯示頁的鎖頭使用同一套授權判斷。

- 插件 ID：`redmine_due_date_protection`
- 版本：1.1.0
- 作者：Jeffrey Chen
- 授權：MIT（沿用 redmine-plugins 儲存庫原有授權，見 LICENSE）。
- 核對日期：2026/12/29
- 核對環境：Redmine 5.1.1.stable 與 7.0.2.stable。

---

## 主要功能

- 系統單一保護開關 protection_enabled，值為字串 '1' 或 '0'。
- 全域授權使用者/群組，加上各專案授權使用者/群組；白名單採聯集。
- 角色具有 modify_due_date（修改到期日）權限時，其成員在該專案視同授權。
- 管理員沒有例外：必須在白名單內，或在該專案具有上述角色權限。
- 新問題或原本沒有到期日的問題，任何人都可以首次設定。
- 已有到期日的問題：未授權者變更或清空到期日時，儲存會失敗並顯示錯誤訊息。
- 編輯表單對未授權者停用到期日輸入框與日期按鈕並加上鎖頭；問題顯示頁另有鎖頭提示。
- 沒有每個專案獨立的 ON/OFF 開關；專案設定是白名單。

---

## 檔案結構 (Tree Structure)

```text
redmine_due_date_protection/
├── init.rb  # 登記 1.1.0、保護開關/白名單、管理及專案選單
├── lib/
│   └── redmine_due_date_protection/
│       └── issue_patch.rb  # Issue 儲存時的到期日檢查與授權判斷
├── app/
│   ├── controllers/
│   │   └── redmine_due_date_protection_controller.rb  # 管理全域及專案設定
│   └── views/
│       ├── hooks/
│       │   └── redmine_due_date_protection/
│       │       ├── _issues_form_details_bottom.html.erb  # 依授權判斷鎖定表單的到期日欄位
│       │       └── _issues_show_details_bottom.html.erb  # 問題顯示頁依授權判斷插入到期日鎖頭
│       ├── redmine_due_date_protection/
│       │   └── index.html.erb  # 管理入口
│       └── settings/
│           └── _redmine_due_date_protection_settings.html.erb  # 全域 ON/OFF、使用者與群組清單、各專案白名單
└── config/
    ├── routes.rb  # 定義全域 index/save 及專案 project/project_sa…
    └── locales/
        ├── en.yml  # 英文保護、設定、授權與錯誤文字
        ├── zh-TW.yml  # 繁體中文保護設定與 modify_due_date 權限標籤
        ├── zh-CN.yml  # 簡體中文保護、設定與授權文字
        └── ja.yml  # 日文保護、設定與授權文字
```

---

## 檔案詳細說明

- `init.rb`：登記 1.1.0、保護開關/白名單、管理及專案選單；直接對 Issue prepend Patch，並載入兩個 View Hook。

- `lib/redmine_due_date_protection/issue_patch.rb`：以 Issue validation 檢查到期日變更，提供 `due_date_modifiable_by?` 授權判斷，並在 Redmine 自動順延後續問題時略過檢查。

- `app/controllers/redmine_due_date_protection_controller.rb`：管理全域及專案設定，檢查對象存在，將保護開關保存為字串 1/0，記錄保存錯誤。

- `app/views/hooks/redmine_due_date_protection/_issues_form_details_bottom.html.erb`：以 `due_date_modifiable_by?` 判斷；既有且原本已有到期日的問題才會停用輸入框、日期圖示並插入鎖頭。

- `app/views/hooks/redmine_due_date_protection/_issues_show_details_bottom.html.erb`：問題顯示頁以同一個 `due_date_modifiable_by?` 判斷是否插入到期日鎖頭。

- `app/views/redmine_due_date_protection/index.html.erb`：管理入口，載入設定 Partial 並提交 save。

- `app/views/settings/_redmine_due_date_protection_settings.html.erb`：全域 ON/OFF、使用者與群組清單、各專案白名單；前端動態新增/刪除列並跳脫選項名稱。

- `config/routes.rb`：定義全域 index/save 及專案 project/project_save 路由。

- `config/locales/en.yml`：英文保護、設定、授權與錯誤文字。

- `config/locales/zh-TW.yml`：繁體中文保護設定與 modify_due_date 權限標籤。

- `config/locales/zh-CN.yml`：簡體中文保護、設定與授權文字。

- `config/locales/ja.yml`：日文保護、設定與授權文字。

---

## 安裝與設定

1. 複製插件目錄至 plugins/ 並重載 Redmine；沒有 Migration。
2. 管理員進入「管理 → 到期日保護設定」或原生插件設定頁。
3. 選擇 ON/OFF，設定全域與各專案的使用者/群組白名單，儲存。
4. 以未授權帳號開啟已有到期日的問題，確認欄位鎖定，且批次編輯或 API 變更到期日會被拒絕。

儲存鍵為 protection_enabled、global_authorized_users、global_authorized_groups、project_settings；專案值包含 authorized_users/authorized_groups。
2026/10/01 目前保護開關讀取為 '1'。
控制器有專案 project/project_save 動作，但目錄缺少 project.html.erb；可從全域設定頁的各專案區塊設定白名單。

---

## 使用技術與實作邏輯

### 授權判斷

編輯表單、問題顯示頁與伺服器端檢查都呼叫 `Issue#due_date_modifiable_by?(user)`，依序判斷：

1. 保護開關為 OFF → 允許。
2. 使用者在全域或該專案的使用者白名單 → 允許。
3. 使用者所屬群組在全域或該專案的群組白名單 → 允許。
4. 使用者在該專案的角色具有 modify_due_date 權限 → 允許。
5. 其餘一律拒絕，包含不在白名單的管理員與匿名使用者。

角色權限直接檢查角色本身，沒有使用 allowed_to?，因為 allowed_to? 會讓所有管理員通過。

### 伺服器端檢查範圍

- 以 Issue validation 實作，凡是經過驗證的儲存都會檢查，包含編輯表單、批次編輯與 REST API。
- 只在「原本已有到期日」且「到期日有變動」時檢查；改成另一個日期或清空都算變動。
- 新建問題，以及原本沒有到期日的問題，不檢查。
- 未授權時整筆儲存失敗並回報錯誤，不會只略過到期日而儲存其他欄位。
- 追蹤標籤停用到期日欄位時，Redmine 會自行清空該值，此情況不檢查。

### 不限制的自動連動

- 母問題的到期日由子問題推算（parent_issue_dates 為 derived）時，Redmine 以略過驗證的方式儲存母問題。
- 前置問題變動時，Redmine 透過 `reschedule_on!` 順延後續問題；Patch 在這段期間略過檢查。

這兩種是 Redmine 的自動連動，不是使用者直接編輯該問題的到期日。未授權者仍可能藉由子問題或關聯間接帶動到期日，變更會留在問題歷程中。

### 掛載方式

Redmine 在自己的 to_prepare 回呼中執行插件的 init.rb，因此 init.rb 直接執行 `Issue.prepend`。
1.0.3 在 init.rb 內另外註冊 to_prepare，該回呼不會被執行，後端檢查因此從未生效。

---

## 使用統計與效能

- 資料庫：使用原生 settings 保存白名單，沒有新資料表。
- 前端/後端授權涉及使用者群組查詢；設定頁載入活躍使用者、群組與專案。
- 相容性：已在 Redmine 5.1.1 與 7.0.2 確認插件載入、授權判斷及兩個 Hook 的輸出。

---

## 最佳實踐建議

- 鎖頭與欄位停用只是提示；實際限制由伺服器端檢查負責。
- 以「既有日期改成另一有效日期」「清空日期」「原本空白首次設定」三種情境驗證要求。
- 要讓某個角色可以修改到期日時，在角色權限勾選「修改到期日」，或把成員加入白名單。
- 專案白名單目前從全域設定頁管理。

---

## 範例與常見設定

- ON，問題原本沒有日期 → 任何人都可以第一次設定。
- ON，已有日期，使用者不在白名單也沒有 modify_due_date → 表單停用日期欄位；以批次編輯或 API 變更會被拒絕。
- 角色有 modify_due_date，但不在白名單 → 可以修改，顯示頁沒有鎖頭。
- 管理員不在白名單 → 與一般使用者相同，無法修改。
- OFF → 不限制。

---

## 安全性與權限

- 全域管理動作要求 require_admin。
- manage_due_date_protection 使用 require: :admin，且只映射 index/save；project/project_save 使用 authorize，但未映射到此管理權限。
- modify_due_date 在表單、顯示頁與伺服器端檢查都會採用；以角色為準，管理員身分本身不算授權。
- 有管理/專案選單登記；專案模板缺失，不能宣稱專案管理介面完整可用。
- 伺服器端檢查在 Issue 儲存時執行，不依賴前端的欄位停用。子問題或關聯造成的自動連動不在檢查範圍。
- 管理員可以修改白名單；本插件防止的是一般使用者自行變更到期日。

---

## 故障排除

- 管理員被鎖住：管理員也必須在白名單內，或在該專案具有 modify_due_date 的角色。
- 儲存時出現「您未獲授權修改此問題的到期日」：該使用者變更或清空了既有的到期日。批次編輯時，已有到期日的問題會儲存失敗。
- 開啟專案設定出錯：目前缺少 app/views/redmine_due_date_protection/project.html.erb。
- 懷疑檢查沒有生效：確認 Patch 是否掛載，結果應為 true。

```bash
RAILS_ENV=production bundle exec ruby -E UTF-8 -r ./config/environment -e 'puts Issue.ancestors.include?(RedmineDueDateProtection::IssuePatch)'
```

---

## 系統要求

- 已核對 Redmine 5.1.1 與 7.0.2；init.rb 沒有 requires_redmine 最低版本檢查。
- 與 Redmine 相容的 Ruby、jQuery 及 View Hook。

---

## 版本異動記錄

### v1.1.0（2026/12/29）

- 伺服器端檢查改在 Issue 儲存時進行並確實掛載；編輯表單、批次編輯與 REST API 都受限制。
- 未授權者不能清空既有的到期日。
- 表單、顯示頁與伺服器端使用同一套授權判斷；modify_due_date 以角色為準，管理員不再因身分自動通過。
- 首次填入到期日後表單重新載入（例如變更狀態）時，不再誤鎖欄位。
- Redmine 的自動連動（母問題推算、後續問題順延）不受限制。
- 移除未曾生效的 IssuesController Patch。

### v1.0.3

現行表單區分新問題與既有日期，包含全域/專案白名單、保護狀態下拉選單及鎖頭 Hook。
2026/10/01 文件補充後端初次啟動未掛載、前後端授權不一致、空白日期放行及專案模板缺失。

---

**版本**：1.1.0  
**作者**：Jeffrey Chen  
**最後更新**：2026/12/29
