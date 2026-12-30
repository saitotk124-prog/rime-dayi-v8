# 小狼毫大易輸入法設定

您好！這是一套給 Windows 上 **RIME 小狼毫（Weasel）** 使用的大易輸入法設定，讓選字和標點的打法接近大易 V-8.0 的習慣。分享者：[saitotk124-prog](https://github.com/saitotk124-prog)。

這套設定可搭配 **Windows 上的小狼毫 0.18.0** 使用。安裝時會一併提供大易四碼和大易三碼。

**第一次使用，請看 [教學.md](教學.md)，裡面有鍵盤圖和一步一步的練習。**

## 功能

- 選字框是橫向的，每列最多 10 個候選字，編號 **0～9**。數字鍵保留給大易拆字使用。
- 第 **0** 個字用空白鍵送出；按空白鍵結束字碼後，直接打下一個字，也會自動送出第 0 個字。
- 第 **1～5** 個字依序按 `'`、`[`、`]`、`-`、`\`；第 **6～9** 個字按住 **Shift**，再按 `'`、`[`、`]`、`-`。

### 標點符號

| 單鍵 | 標點 |
| --- | --- |
| `'` | ， |
| `[` | 。 |
| `]` | ？ |
| `-` | 、 |
| `\` | ； |
| `` ` `` | ： |

上面的單鍵標點要在前一個字送出後使用；正在輸入或選字時，這些鍵大多用來選字。

先按 **`=`**，再按其他符號，可以輸入全形符號。例如先按 `=` 再按 `/`，會得到「／」。

| 兩個碼 | 標點 |
| --- | --- |
| `,m` | ， |
| `.m` | 。、．、… |
| `dm` | ； |
| `gm` | ！ |
| `jm` | ？ |
| `lm` | ： |
| `mm` | 、 |
| `rm` | 「 |
| `tm` | 」 |

### 切換方式

- 按 **F4**，從選單切換 **大易三碼／大易四碼**。
- 單獨按一下 **Shift**，切換 **中文／英文**。

## 安裝方式

1. **先安裝小狼毫。** 如果電腦還沒有小狼毫，請到 [小狼毫官方下載頁](https://github.com/rime/weasel/releases)，下載並安裝官方版本（建議 [0.18.0](https://github.com/rime/weasel/releases/tag/0.18.0)，檔案為 `weasel-0.18.0.0-installer.exe`），安裝時選擇繁體中文。已經安裝的話，直接看下一步。
2. **下載這套設定。** 在本頁按 **Code** → **Download ZIP**（下載壓縮檔）。
3. **完整解壓縮。** 在下載的壓縮檔上按右鍵，選擇「全部解壓縮」，再打開解壓縮後的資料夾。
4. **連上網路**，直接點兩下 **安裝.cmd**。不需要另外選擇「以系統管理員身分執行」。
5. 看到「完成！」後按 Enter。接著按 **Win + 空白鍵**，選擇「小狼毫」。

安裝程式會從原始出處下載固定版本的大易碼表，檢查檔案無誤後，在您的電腦上轉換格式。接著備份整個原有的 `%APPDATA%\Rime` 資料夾，放入新設定，並讓小狼毫重新部署。備份會放在 `%APPDATA%` 底下，名稱以 **Rime-大易備份-** 開頭。如果下載失敗，原本的設定不會變更。

**請注意：** 這套設定會取代 `default.custom.yaml` 和 `weasel.custom.yaml`，小狼毫的輸入方案會改成大易四碼和大易三碼。原本使用其他小狼毫方案的人，安裝前請先了解這一點；原有設定都可以從備份還原。Windows 裡的其他輸入法（例如微軟注音、微軟大易）都會保留。

從網路下載的檔案，Windows 可能會顯示安全性提醒。這套設定沒有數位簽章；請確認檔案來自這個儲存庫，再決定是否執行。

### 每次重新安裝

每次執行安裝程式，都會另存一份當下設定的完整備份。想回到 **第一次安裝這套設定之前** 的狀態，請選擇最舊的那一份備份。

## 還原與移除

### 還原原本的設定

1. 在解壓縮的資料夾中，點兩下 **還原.cmd**。
2. 輸入想還原的備份編號，按 Enter。
3. 輸入 **Y**，按 Enter 確認。

還原程式會把小狼毫的設定資料夾恢復成備份當時的樣子，也會另外保存還原前的設定，放在 `%APPDATA%` 底下、名稱以 **Rime-大易還原前-** 開頭的資料夾。

如果要手動還原，可以按 **Win + R**，輸入 `%APPDATA%`。先關閉小狼毫，把目前的 **Rime** 資料夾改名保留，再把所選備份資料夾裡的 **Rime** 資料夾複製到 `%APPDATA%`，然後開啟小狼毫。如果選的備份裡沒有 **Rime** 資料夾，而且 `還原資訊.json` 中的 `existed` 是 `false`，表示當時原本就沒有這個資料夾。

### 移除

- **只移除這套設定：** 依照上面的步驟還原。如果當時原本沒有任何小狼毫設定，還原後小狼毫會使用它自己的預設設定。
- **連小狼毫一起移除：** 到「控制台」→「程式和功能」，找到「小狼毫輸入法」，選擇解除安裝。
- 確定不再需要時，可以自行刪除 `%APPDATA%\Rime`，以及同一位置的備份資料夾。刪除前請確認裡面沒有想保留的設定。

## 沒有包含的功能

這套設定主要用來輸入單字和標點，沒有包含大易詞庫版的詞庫（詞彙、地址、金額快打），也沒有關聯詞視窗。

## 授權

### 本儲存庫的自製內容

`Rime` 資料夾裡由 saitotk124-prog 提供的設定與程式、安裝及還原腳本，以及本儲存庫的說明和自製圖片，採用 **MIT 授權**，內容請見 [LICENSE](LICENSE)。這項授權不包括第三方的大易碼表和小狼毫軟體。

### 大易碼表

大易三碼和大易四碼的碼表來自 [chinese-opendesktop/cin-tables](https://github.com/chinese-opendesktop/cin-tables)。**本儲存庫沒有附上或散佈這些碼表。** 安裝程式會在使用者的電腦上下載以下固定版本，再於本機轉換：

- [dayi3.cin](https://github.com/chinese-opendesktop/cin-tables/blob/ea28d61b50950b3738e3f401e5828478d303d0fe/dayi3.cin)
- [dayi4.cin](https://github.com/chinese-opendesktop/cin-tables/blob/ea28d61b50950b3738e3f401e5828478d303d0fe/dayi4.cin)

轉換只改變檔案格式、去除重複項目，並讓三碼方案保留單字，**沒有更改任何字的編碼**。輸入時顯示的字根也由安裝程式從下載的碼表產生。

`dayi4.cin` 開頭的授權說明原文如下：

> 本表格由太易資訊公司 (http://www.dayi.com) 授權，開放給使用者下載使用。
>
> 使用者不得任意更改此表格中每個字的編碼規則並重新散佈，但允許改變此表格
> 的格式以適合其他平台或輸入法軟體使用。

`dayi3.cin` 開頭只標示「# hkfonts from snik」，該檔案本身沒有另外列出授權條款。cin-tables 儲存庫整體附有 CC0 1.0 授權文件。這些碼表仍依其原有條件使用。

### 小狼毫

[小狼毫](https://github.com/rime/weasel) 由 RIME 開發者提供，採用 **GNU 通用公共授權條款第 3 版（GPLv3）**。本儲存庫沒有附上小狼毫的程式或安裝檔，請使用者自行從官方頁面下載。

## English summary

A configuration for RIME Weasel on Windows that adds Dayi (大易) input with V-8.0-style selection keys and punctuation. Install [Weasel](https://github.com/rime/weasel/releases) first, download and extract this repository, then double-click **安裝.cmd** while online. The script downloads the original Dayi tables from a pinned commit of cin-tables and converts them locally; the tables and Weasel itself are not included in this repository. Use **還原.cmd** to restore a backup. The author's own files are licensed under MIT.
