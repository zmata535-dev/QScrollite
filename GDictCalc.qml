import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "GDictCalc.js" as Scientific
import "PanelPlacement.js" as PanelPlacement

PanelWindow {
    id: root

    component VerticalOverflowFade: Item {
        property var target: null
        property color fadeColor: "#161d2a"
        anchors.fill: parent
        z: 2

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 18
            visible: parent.target !== null && parent.target.contentHeight > parent.target.height + 1 &&
                parent.target.contentY > 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: fadeColor }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        Rectangle {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: 18
            visible: parent.target !== null && parent.target.contentHeight > parent.target.height + 1 &&
                parent.target.contentY + parent.target.height < parent.target.contentHeight - 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 1.0; color: fadeColor }
            }
        }
    }

    required property var service

    screen: Quickshell.screens[0]
    visible: service.gDictCalcOpen
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    WlrLayershell.layer: service.raisedCardModule === "gdictcalc" ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.namespace: "quickshell-gdictcalc"
    WlrLayershell.keyboardFocus: visible && (focusedInput || comboPopupOpen)
        ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    mask: Region { Region { item: card } }
    onComboPopupOpenChanged: {
        if (!comboPopupOpen && !cardHover.hovered)
            releaseKeyboardFocus()
    }
    property real cardX: -500
    property real openTargetX: 12
    property string focusAtOpen: ""
    property bool openingScheduled: false
    property var focusedInput: null
    readonly property real widthScale: 0.84
    readonly property bool comboPopupOpen:
        languageFrom.popup.visible || languageSelect.popup.visible ||
        convertCategory.popup.visible || targetSelect.popup.visible

    function updateOpenTarget() {
        var requestedX = PanelPlacement.oppositeTargetX(
            service, root.screen.x, root.width, card.width, 12)
        var margin = Math.min(12, Math.max(0, (root.width - card.width) / 2))
        var maxX = Math.max(margin, root.width - card.width - margin)
        openTargetX = Math.max(margin, Math.min(requestedX, maxX))
    }

    function placeOppositeFocusedWindow() {
        updateOpenTarget()
        cardX = PanelPlacement.leftEntryX(root.screen.x, card.width, 12)
    }

    function repositionForFocusedApp(force) {
        Qt.callLater(function() {
            if (!root.visible || PanelPlacement.switcherActive(root.service)) return
            var activeId = String(root.service.activeWindowId || "")
            if (!force && (!activeId || activeId === root.focusAtOpen)) return
            root.focusAtOpen = activeId
            root.updateOpenTarget()
            slideIn.stop()
            moveToOpenSide.restart()
        })
    }

    function openAtOppositeSide() {
        if (!visible || slideIn.running || openingScheduled) return
        openingScheduled = true
        if (dictionaryMode) releaseKeyboardFocus()
        focusAtOpen = String(service.activeWindowId || "")
        Qt.callLater(function() {
            root.openingScheduled = false
            if (!root.visible || card.width <= 0 || root.width <= 0) return
            root.placeOppositeFocusedWindow()
            slideIn.to = root.openTargetX
            slideIn.restart()
        })
    }

    function movePointerToSearchBox() {
        if (!root.visible || !calcField.visible || root.service.activeCompositor !== "hyprland") return
        var point = calcField.mapToGlobal(calcField.width / 2, calcField.height / 2)
        Quickshell.execDetached([
            "hyprctl", "eval",
            "hl.dispatch(hl.dsp.cursor.move({ x = " + Math.round(point.x)
                + ", y = " + Math.round(point.y) + " }))"
        ])
        root.focusSearchBox()
    }

    NumberAnimation {
        id: slideIn
        target: root
        property: "cardX"
        to: root.openTargetX
        duration: 300
        easing.type: Easing.OutCubic
        onFinished: {
            root.focusSearchBox()
            pointerToSearchBoxTimer.restart()
        }
    }

    Timer {
        id: pointerToSearchBoxTimer
        interval: 80
        repeat: false
        onTriggered: root.movePointerToSearchBox()
    }

    NumberAnimation {
        id: moveToOpenSide
        target: root
        property: "cardX"
        to: root.openTargetX
        duration: 300
        easing.type: Easing.OutCubic
    }

    Connections {
        target: root.service
        function onActiveWindowIdChanged() {
            var activeId = String(root.service.activeWindowId || "")
            if (!activeId) return
            root.repositionForFocusedApp(false)
        }
        function onOpenChanged() { if (!root.service.open) root.repositionForFocusedApp(true) }
        function onAppSwitcherHoveredChanged() {
            if (!root.service.appSwitcherHovered) root.repositionForFocusedApp(true)
        }
        function onMoveCardsRightRequested() { root.repositionForFocusedApp(true) }
    }

    Shortcut {
        sequence: "Ctrl+T"
        context: Qt.WindowShortcut
        enabled: root.visible && languageFrom.currentText !== languageSelect.currentText
        onActivated: root.openGoogleTranslation()
    }
    Shortcut {
        sequence: "Ctrl+W"
        context: Qt.WindowShortcut
        enabled: root.visible
        onActivated: root.searchWeather()
    }
    Shortcut {
        sequence: "Ctrl+P"
        context: Qt.WindowShortcut
        enabled: root.visible
        onActivated: root.openWebSearch("current price")
    }
    Shortcut {
        sequence: "Ctrl+O"
        context: Qt.WindowShortcut
        enabled: root.visible
        onActivated: root.openWebConversion()
    }
    Shortcut {
        sequence: "Ctrl+S"
        context: Qt.WindowShortcut
        enabled: root.visible
        onActivated: root.openWebSearch()
    }
    Shortcut {
        sequence: "Ctrl+L"
        context: Qt.WindowShortcut
        enabled: root.visible
        onActivated: root.showDetectedColor()
    }
    Shortcut {
        sequence: "Ctrl+D"
        context: Qt.WindowShortcut
        enabled: root.visible
        onActivated: {
            if (root.dictionaryMode) {
                root.dictionaryMode = false
                root.colorResult = false
                root.statusText = ""
                Qt.callLater(function() { calcField.forceActiveFocus() })
            } else {
                root.searchDefinition()
            }
        }
    }

    property bool dictionaryMode: false
    property bool definitionRequested: false
    property bool translationRequested: false
    property string expression: service.gDictCalcSavedExpression
    onExpressionChanged: service.gDictCalcSavedExpression = expression
    property string statusText: ""
    property string lastGoogleQuery: ""
    property string lastGoogleUrl: ""
    property string googleSearchSourceLanguage: ""
    property string googleSearchTargetLanguage: ""
    property string googleResultTitle: ""
    property string googleResultText: ""
    property string dictionaryPhonetic: ""
    property var dictionaryMeanings: []
    property bool definitionSecondLanguageTried: false
    property bool weatherResult: false
    property bool colorResult: false
    property string detectedColor: ""
    property bool dictionaryApiResult: false
    property string dictionarySourceUrl: ""
    property bool searching: false
    property int googleSearchGeneration: 0
    readonly property string weatherUrl: "https://wttr.in/" +
        encodeURIComponent(weatherProcess.location).replace(/%20/g, "+")
    readonly property string weatherImageUrl: weatherProcess.imageLocation.length
        ? "https://wttr.in/" + encodeURIComponent(weatherProcess.imageLocation).replace(/%20/g, "+") + ".png?F2"
        : ""
    readonly property string calculationResult: {
        var result = Scientific.evaluate(expression)
        return result ? result.value : ""
    }
    readonly property var languages: [
        "Bahasa Indonesia", "English", "Spanish", "French", "German", "Italian",
        "Portuguese", "Japanese", "Korean", "Chinese (Simplified)", "Arabic",
        "Russian", "Hindi", "Dutch", "Turkish", "Vietnamese", "Thai",
        "Polish", "Swedish", "Greek", "Hebrew", "Ukrainian", "Bengali",
        "Malay", "Filipino"
    ]
    function dictionaryLanguageCode(language) {
        var codes = {
            "Bahasa Indonesia": "id", "English": "en", "Spanish": "es",
            "French": "fr", "German": "de", "Italian": "it", "Portuguese": "pt-BR",
            "Japanese": "ja", "Korean": "ko", "Chinese (Simplified)": "zh-CN",
            "Arabic": "ar", "Russian": "ru", "Hindi": "hi", "Dutch": "nl",
            "Turkish": "tr", "Vietnamese": "vi", "Thai": "th", "Polish": "pl",
            "Swedish": "sv", "Greek": "el", "Hebrew": "he", "Ukrainian": "uk",
            "Bengali": "bn", "Malay": "ms", "Filipino": "tl"
        }
        return codes[language] || "en"
    }
    function hasUniversalUnit(value) {
        var units = [
            "USD", "US dollar", "US dollars", "dollar", "dollars",
            "EUR", "euro", "euros",
            "GBP", "pound sterling",
            "JPY", "yen",
            "IDR", "rupiah",
            "CNY", "yuan", "RMB",
            "AUD", "CAD", "CHF", "INR", "rupee", "rupees",
            "m", "meter", "meters", "metre", "metres",
            "km", "kilometer", "kilometers", "kilometre", "kilometres",
            "mi", "mile", "miles",
            "ft", "foot", "feet",
            "in", "inch", "inches",
            "kg", "kilogram", "kilograms",
            "g", "gram", "grams",
            "lb", "lbs", "pound", "pounds",
            "oz", "ounce", "ounces",
            "ton", "tons", "tonne", "tonnes",
            "B", "byte", "bytes",
            "KB", "kilobyte", "kilobytes",
            "MB", "megabyte", "megabytes",
            "GB", "gigabyte", "gigabytes",
            "TB", "terabyte", "terabytes",
            "bit", "bits",
            "Kbit", "kilobit", "kilobits",
            "Mbit", "megabit", "megabits",
            "Gbit", "gigabit", "gigabits",
            "Tbit", "terabit", "terabits"
        ]
        var text = String(value || "")
        for (var i = 0; i < units.length; i++) {
            var escaped = units[i].replace(/[.*+?^${}()|[\]\\]/g, "\\$&")
            var pattern = new RegExp("(^|[^A-Za-z])" + escaped + "(?=$|[^A-Za-z])", "i")
            if (pattern.test(text)) return true
        }
        return false
    }
    readonly property var targetOptions: {
        switch (convertCategory.currentIndex) {
        case 1: return ["meters", "kilometers", "miles", "feet", "inches"]
        case 2: return ["kilograms", "grams", "pounds", "ounces", "tons"]
        case 3: return ["bytes", "kilobytes", "megabytes", "gigabytes", "terabytes", "bits", "kilobits", "megabits", "gigabits", "terabits"]
        case 4: return []
        default: return ["USD", "EUR", "JPY", "GBP", "CNY", "AUD", "CAD", "CHF", "INR", "IDR"]
        }
    }

    Process {
        id: googleSearchProcess
        property int requestGeneration: 0
        command: {
            var configHome = Quickshell.env("XDG_CONFIG_HOME") || ((Quickshell.env("HOME") || "") + "/.config")
            return ["python3", configHome + "/quickshell/GoogleSearch.py", root.lastGoogleQuery]
        }
        running: false

        stdout: StdioCollector { id: googleSearchOutput }
        stderr: StdioCollector { id: googleSearchError }

        onExited: function(exitCode, exitStatus) {
            root.searching = false
            if (requestGeneration !== root.googleSearchGeneration) return
            if (exitCode !== 0) {
                root.statusText = "Google search couldn't be fetched."
                root.googleResultTitle = ""
                root.googleResultText = googleSearchError.text.trim() || "Check that curl and network access are available."
                return
            }
            try {
                var response = JSON.parse(googleSearchOutput.text.trim())
                if (response.ok) {
                    root.statusText = ""
                    root.googleResultTitle = response.title || "Google answer"
                    root.googleResultText = response.text || "Google returned an empty answer."
                } else {
                    root.statusText = response.message || "Google did not return a readable answer to curl."
                    root.googleResultTitle = ""
                    root.googleResultText = response.text || ""
                }
            } catch (e) {
                root.statusText = "Google returned a response that couldn't be read."
                root.googleResultTitle = ""
                root.googleResultText = "Open the Google search to view its response."
            }
        }
    }

    Process {
        id: weatherProcess
        property string location: ""
        property string imageLocation: ""
        property bool localLookup: false
        command: ["curl", "--fail", "--silent", "--show-error", "--max-time", "15",
            root.weatherUrl + "?format=j1"]
        running: false
        stdout: StdioCollector { id: weatherOutput }
        stderr: StdioCollector { id: weatherError }

        onExited: function(exitCode, exitStatus) {
            root.searching = false
            if (exitCode !== 0) {
                root.statusText = "Weather service request failed."
                root.googleResultText = weatherError.text.trim() || "Check your network connection and try again."
                return
            }
            var resolvedLocation = location
            var resolvedAreaName = ""
            try {
                var data = JSON.parse(String(weatherOutput.text || "").trim())
                var area = data.nearest_area && data.nearest_area.length ? data.nearest_area[0] : null
                if (area) {
                    resolvedAreaName = area.areaName && area.areaName.length
                        ? String(area.areaName[0].value || "").trim() : ""
                    var locationParts = [area.areaName, area.region, area.country].map(function(value) {
                        return value && value.length ? String(value[0].value || "").trim() : ""
                    }).filter(function(value, index, values) {
                        return value && values.indexOf(value) === index
                    })
                    if (locationParts.length) resolvedLocation = locationParts.join(", ")
                }
            } catch (e) {}
            weatherProcess.imageLocation = location || resolvedAreaName
            root.statusText = ""
            root.googleResultTitle = weatherProcess.localLookup
                ? "Local weather: " + (resolvedLocation || "near you")
                : "Weather report: " + location + " ~ " + resolvedLocation
            root.googleResultText = ""
        }
    }

    Process {
        id: dictionaryProcess
        property string word: ""
        property string languageCode: "en"
        property string resultLanguage: "English"
        command: ["curl", "--fail", "--silent", "--show-error", "--max-time", "12",
            "https://api.dictionaryapi.dev/api/v2/entries/" + languageCode + "/" + encodeURIComponent(word)]
        running: false
        stdout: StdioCollector { id: dictionaryOutput }
        stderr: StdioCollector { id: dictionaryError }

        onExited: function(exitCode, exitStatus) {
            root.searching = false
            if (exitCode !== 0) {
                root.trySecondDefinitionLanguage()
                return
            }
            try {
                var entries = JSON.parse(dictionaryOutput.text.trim())
                var entry = entries && entries.length ? entries[0] : null
                if (!entry || !entry.meanings || !entry.meanings.length) {
                    root.trySecondDefinitionLanguage()
                    return
                }
                var phonetic = String(entry.phonetic || "")
                if (!phonetic && entry.phonetics) {
                    for (var phoneticIndex = 0; phoneticIndex < entry.phonetics.length; phoneticIndex++) {
                        if (entry.phonetics[phoneticIndex].text) {
                            phonetic = String(entry.phonetics[phoneticIndex].text)
                            break
                        }
                    }
                }
                var meanings = []
                for (var meaningIndex = 0; meaningIndex < entry.meanings.length; meaningIndex++) {
                    var sourceMeaning = entry.meanings[meaningIndex]
                    var definitions = []
                    var sourceDefinitions = sourceMeaning.definitions || []
                    for (var definitionIndex = 0; definitionIndex < sourceDefinitions.length; definitionIndex++) {
                        var sourceDefinition = sourceDefinitions[definitionIndex]
                        if (!sourceDefinition.definition) continue
                        definitions.push({
                            definition: String(sourceDefinition.definition),
                            example: String(sourceDefinition.example || "")
                        })
                    }
                    if (definitions.length) meanings.push({
                        partOfSpeech: String(sourceMeaning.partOfSpeech || "Definition"),
                        definitions: definitions
                    })
                }
                if (!meanings.length) {
                    root.trySecondDefinitionLanguage()
                    return
                }
                root.dictionaryApiResult = true
                root.weatherResult = false
                root.definitionRequested = true
                root.translationRequested = false
                root.dictionaryPhonetic = phonetic
                root.dictionaryMeanings = meanings
                root.statusText = ""
                root.googleResultTitle = String(entry.word || dictionaryProcess.word)
                root.googleResultText = root.formatDefinitions(root.googleResultTitle, phonetic, meanings)
                root.googleSearchTargetLanguage = dictionaryProcess.resultLanguage
                var sourceUrl = ""
                if (entry.sourceUrls && entry.sourceUrls.length)
                    sourceUrl = String(entry.sourceUrls[0])
                root.dictionarySourceUrl = sourceUrl
                if (sourceUrl) root.lastGoogleUrl = sourceUrl
                if (root.definitionSecondLanguageTried)
                    root.statusText = "Definition found in " + dictionaryProcess.resultLanguage + "."
                root.dictionaryMode = true
                root.searching = false
            } catch (e) {
                root.trySecondDefinitionLanguage()
            }
        }
    }

    function close() {
        service.gDictCalcOpen = false
    }

    function setInputFocus(field, focused) {
        if (focused) {
            focusedInput = field
            return
        }
        Qt.callLater(function() {
            if (!root || !field) return
            if (root.focusedInput === field && !field.activeFocus)
                root.focusedInput = null
        })
    }

    function focusSearchBox() {
        if (!root.visible || root.dictionaryMode) return
        Qt.callLater(function() {
            if (!root || !root.visible || root.dictionaryMode) return
            if (!calcField || !calcField.visible || !calcField.enabled) return
            root.focusedInput = calcField
            calcField.forceActiveFocus()
            calcField.cursorPosition = calcField.text.length
        })
    }

    function releaseKeyboardFocus() {
        var field = focusedInput
        focusedInput = null
        if (field) field.focus = false
    }

    function handleShortcut(event) {
        if (event.key === Qt.Key_Escape) {
            root.close()
            event.accepted = true
        }
    }

    function insertToken(token) {
        var start = calcField.selectionStart
        var end = calcField.selectionEnd
        if (start < 0 || end < 0) start = end = calcField.cursorPosition
        expression = expression.slice(0, start) + token + expression.slice(end)
        Qt.callLater(function() {
            calcField.forceActiveFocus()
            calcField.cursorPosition = start + token.length
        })
    }

    function copyCalculation() {
        if (!calculationResult) return
        Quickshell.execDetached(["bash", "-c", "printf '%s' \"$1\" | wl-copy", "gdictcalc-copy", calculationResult])
    }

    function copyResult() {
        if (!googleResultText) return
        Quickshell.execDetached(["bash", "-c", "printf '%s' \"$1\" | wl-copy", "gdictcalc-copy-result", googleResultText])
    }

    function findColorInText(value) {
        var matches = String(value || "").match(/#[0-9a-fA-F]{3,8}(?![0-9a-fA-F])|[a-zA-Z]+/g) || []
        for (var i = 0; i < matches.length; i++) {
            var candidate = matches[i]
            if (candidate.charAt(0) === "#" && !/^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{4}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(candidate))
                continue
            var parsed = Qt.color(candidate)
            if (parsed && parsed.valid) return candidate
        }
        return ""
    }

    function showDetectedColor() {
        var searchText = String(expression || "").trim()
        if (searchText.charAt(0) !== "#") searchText = "#" + searchText
        var found = findColorInText(searchText)
        if (!found) {
            colorResult = false
            weatherResult = false
            dictionaryApiResult = false
            dictionarySourceUrl = ""
            dictionaryMode = true
            googleResultTitle = "Color"
            googleResultText = ""
            statusText = "No color found. Try a color name or hex value, such as blue or #89a9ff."
            return
        }
        detectedColor = found
        colorResult = true
        weatherResult = false
        dictionaryApiResult = false
        dictionarySourceUrl = ""
        definitionRequested = false
        translationRequested = false
        dictionaryMode = true
        statusText = ""
        googleResultTitle = "Color detected from your text"
        googleResultText = ""
    }

    function formatDefinitions(word, phonetic, meanings) {
        var lines = [String(word || "") + (phonetic ? "  " + phonetic : "")]
        for (var i = 0; i < meanings.length; i++) {
            var meaning = meanings[i]
            lines.push(String(meaning.partOfSpeech || "Definition").toUpperCase())
            for (var j = 0; j < meaning.definitions.length; j++) {
                var item = meaning.definitions[j]
                lines.push("• " + item.definition)
                if (item.example) lines.push("  Example: “" + item.example + "”")
            }
        }
        return lines.join("\n")
    }

    function calculate() {
        if (!calculationResult) return
        expression = calculationResult
        Qt.callLater(function() {
            calcField.forceActiveFocus()
            calcField.cursorPosition = calcField.text.length
        })
    }

    function searchGoogle(kind, skipDictionary, fallbackToEnglish) {
        if (googleSearchProcess.running) {
            statusText = "Wait for the current Google search to finish."
            return
        }
        var value = expression.trim()
        if (!value) {
            statusText = "Enter a word or value to search."
            return
        }

        var sourceLanguage = languageFrom.currentText
        colorResult = false
        var targetLanguage = fallbackToEnglish === true ? "English" : languageSelect.currentText
        var sameLanguage = sourceLanguage.toLowerCase() === targetLanguage.toLowerCase()
        googleSearchSourceLanguage = sourceLanguage
        googleSearchTargetLanguage = targetLanguage
        var text = value
        weatherResult = false
        dictionaryApiResult = false
        dictionarySourceUrl = ""
        dictionaryMeanings = []
        dictionaryPhonetic = ""
        if (kind === "translate") {
            if (fallbackToEnglish === true || !sameLanguage)
                text = "translate " + value + " from " + sourceLanguage + " to " + targetLanguage
            else
                text = "define " + value + " in " + sourceLanguage
        }
        else if (kind === "convert") {
            var target = convertCategory.currentIndex === 4
                ? customTarget.text.trim() : targetSelect.currentText
            if (!target) {
                statusText = "Enter a custom unit, currency, or target."
                return
            }
            text = "convert " + value + " to " + target
        }
        else if (kind === "price") text = value + " current price"

        definitionRequested = kind === "translate" && sameLanguage && fallbackToEnglish !== true
        translationRequested = kind === "translate" && !definitionRequested

        if (kind === "translate" && sameLanguage && skipDictionary !== true) {
            lastGoogleQuery = text
            lastGoogleUrl = "https://www.google.com/search?q=" + encodeURIComponent(text).replace(/%20/g, "+")
            dictionaryProcess.word = value
            dictionaryProcess.languageCode = dictionaryLanguageCode(sourceLanguage)
            dictionaryMode = true
            googleResultTitle = ""
            googleResultText = ""
            statusText = "Looking up the definition…"
            searching = true
            dictionaryProcess.running = true
            return
        }

        lastGoogleQuery = text
        lastGoogleUrl = "https://www.google.com/search?q=" + encodeURIComponent(text).replace(/%20/g, "+")
        if (kind !== "translate") {
            definitionRequested = false
            translationRequested = false
        }
        dictionaryMode = true
        googleSearchGeneration++
        googleSearchProcess.requestGeneration = googleSearchGeneration
        googleResultTitle = ""
        googleResultText = ""
        statusText = "Fetching Google's answer…"
        searching = true
        googleSearchProcess.running = false
        Qt.callLater(function() {
            if (root.visible && googleSearchGeneration === googleSearchProcess.requestGeneration)
                googleSearchProcess.running = true
        })
    }

    function searchWeather() {
        if (weatherProcess.running || googleSearchProcess.running) {
            statusText = "Wait for the current search to finish."
            return
        }
        var requestedPlace = expression.trim()
        var place = requestedPlace || String(service.localWeatherLocation || "Jakarta").trim()
        weatherResult = true
        colorResult = false
        dictionaryApiResult = false
        dictionarySourceUrl = ""
        definitionRequested = false
        translationRequested = false
        weatherProcess.location = place
        weatherProcess.imageLocation = place
        weatherProcess.localLookup = !requestedPlace
        dictionaryMode = true
        googleResultTitle = ""
        googleResultText = ""
        statusText = "Fetching today's weather…"
        lastGoogleUrl = weatherImageUrl
        searching = true
        weatherProcess.running = true
    }

    function openGoogleQuery(query) {
        root.service.openUrlAndFocusBrowser("https://www.google.com/search?q=" + encodeURIComponent(query).replace(/%20/g, "+"))
        root.close()
    }

    function openWebSearch(suffix) {
        var query = expression.trim()
        if (!query) {
            statusText = "Enter text to search."
            return
        }
        if (suffix) query = query + " " + suffix
        openGoogleQuery(query)
    }

    function openWebConversion() {
        var value = expression.trim()
        if (!value) {
            statusText = "Enter a word or value to search."
            return
        }
        var target = convertCategory.currentIndex === 4
            ? customTarget.text.trim() : targetSelect.currentText
        if (!target) {
            statusText = "Enter a custom unit, currency, or target."
            return
        }
        openGoogleQuery("convert " + value + " to " + target)
    }

    function searchDefinition() {
        if (dictionaryProcess.running || googleSearchProcess.running || weatherProcess.running) {
            statusText = "Wait for the current search to finish."
            return
        }
        var value = expression.trim()
        if (!value) {
            statusText = "Enter a word to define."
            return
        }

        colorResult = false
        weatherResult = false
        dictionaryApiResult = false
        dictionarySourceUrl = ""
        dictionaryMeanings = []
        dictionaryPhonetic = ""
        definitionRequested = true
        translationRequested = false
        dictionaryMode = true
        googleSearchSourceLanguage = languageFrom.currentText
        googleSearchTargetLanguage = languageFrom.currentText
        definitionSecondLanguageTried = false
        lastGoogleQuery = ""
        lastGoogleUrl = ""
        googleResultTitle = ""
        googleResultText = ""
        statusText = "Looking up the definition…"
        searching = true
        dictionaryProcess.word = value
        dictionaryProcess.resultLanguage = languageFrom.currentText
        dictionaryProcess.languageCode = dictionaryLanguageCode(languageFrom.currentText)
        dictionaryProcess.running = true
    }

    function trySecondDefinitionLanguage() {
        if (!root.visible || !root.definitionRequested) return
        if (!definitionSecondLanguageTried && languageSelect.currentText !== languageFrom.currentText) {
            definitionSecondLanguageTried = true
            dictionaryProcess.resultLanguage = languageSelect.currentText
            dictionaryProcess.languageCode = dictionaryLanguageCode(languageSelect.currentText)
            statusText = "No entry in " + languageFrom.currentText + "; trying " + languageSelect.currentText + "…"
            searching = true
            dictionaryProcess.running = true
            return
        }
        showDefinitionFallback()
    }

    function showDefinitionFallback() {
        if (!root.visible || !root.definitionRequested) return
        dictionaryApiResult = false
        dictionarySourceUrl = ""
        dictionaryMeanings = []
        dictionaryPhonetic = ""
        googleResultTitle = expression.trim()
        googleResultText = ""
        statusText = definitionSecondLanguageTried
            ? "No dictionary entry was found in " + languageFrom.currentText + " or " + languageSelect.currentText + "."
            : "No dictionary entry was found for this word in " + languageFrom.currentText + "."
        searching = false
    }

    function openGoogleTranslation() {
        var value = expression.trim()
        if (!value) return
        var sourceCode = dictionaryLanguageCode(languageFrom.currentText)
        var targetCode = dictionaryLanguageCode(languageSelect.currentText)
        var url = "https://translate.google.com/?sl=" + encodeURIComponent(sourceCode) +
            "&tl=" + encodeURIComponent(targetCode) + "&text=" +
            encodeURIComponent(value) + "&op=translate"
        root.service.openUrlAndFocusBrowser(url)
        root.close()
    }

    onVisibleChanged: {
        if (visible) {
            moveToOpenSide.stop()
            openAtOppositeSide()
            focusSearchBox()
        } else {
            slideIn.stop()
            moveToOpenSide.stop()
            releaseKeyboardFocus()
        }
    }

    Component.onCompleted: {
        if (visible) openAtOppositeSide()
    }

    onWidthChanged: {
        if (visible && !slideIn.running && !moveToOpenSide.running && cardX !== openTargetX)
            openAtOppositeSide()
    }

    Item {
        anchors.fill: parent

        Rectangle {
            id: card
            readonly property real baseWidth: Math.max(0, Math.min(480, root.width - 24) * root.widthScale)
            readonly property real horizontalChrome: 40 * root.widthScale
            width: root.weatherResult && root.googleResultTitle.length > 0 &&
                weatherImage.status === Image.Ready && weatherImage.sourceSize.width > 0
                ? Math.min(root.width - 24, Math.max(baseWidth, weatherImage.sourceSize.width + horizontalChrome))
                : baseWidth
            height: Math.min(content.implicitHeight + 30, root.height - 48)
            x: Math.min(root.cardX, Math.max(12, root.width - width - 12))
            y: (parent.height - height) / 2
            radius: 14
            color: "#111722"
            border.color: "#3b4a63"
            border.width: 1

            TapHandler {
                acceptedButtons: Qt.LeftButton
                onPressedChanged: {
                    if (pressed) root.service.raiseCardModule("gdictcalc")
                }
            }

            HoverHandler {
                id: cardHover
                onHoveredChanged: {
                    if (!hovered && !root.comboPopupOpen) {
                        root.releaseKeyboardFocus()
                    }
                }
            }

            ColumnLayout {
                z: 1
                id: content
                anchors.fill: parent
                anchors.topMargin: 12
                anchors.bottomMargin: 12
                anchors.leftMargin: 12 * root.widthScale
                anchors.rightMargin: 12 * root.widthScale
                spacing: 7

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: root.dictionaryMode
                            ? (root.definitionRequested ? "Definition"
                                : (root.translationRequested ? "Translation" : "Result"))
                            : "Question"
                        color: "#e2e8f0"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 17
                    }

                    Item { Layout.fillWidth: true }

                    ShellButton {
                        font.pixelSize: 10
                        focusPolicy: Qt.NoFocus
                        visible: root.dictionaryMode
                        text: "<< Question"
                        onClicked: {
                            root.dictionaryMode = false
                            root.definitionRequested = false
                            root.translationRequested = false
                            root.statusText = ""
                            root.lastGoogleUrl = ""
                            root.googleResultTitle = ""
                            root.googleResultText = ""
                            root.dictionarySourceUrl = ""
                            root.colorResult = false
                            Qt.callLater(function() {
                                root.focusSearchBox()
                            })
                        }
                    }

                    ShellButton {
                        font.pixelSize: 10
                        focusPolicy: Qt.NoFocus
                        visible: root.dictionaryMode && root.googleResultText.length > 0
                        text: "Copy"
                        onClicked: root.copyResult()
                    }

                    ShellButton {
                        font.pixelSize: 10
                        focusPolicy: Qt.NoFocus
                        text: "×"
                        onClicked: root.close()
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 5

                    ShellTextField {
                        id: calcField
                        visible: !root.dictionaryMode
                        Layout.fillWidth: true
                        placeholderText: "Search · blank = local weather"
                        text: root.expression
                        rightPadding: 38 * root.widthScale
                        selectByMouse: true
                        onTextEdited: root.expression = text
                        onAccepted: root.calculate()
                        onActiveFocusChanged: root.setInputFocus(calcField, activeFocus)
                        Keys.onPressed: function(event) { root.handleShortcut(event) }

                        ShellButton {
                            id: searchClearButton
                            font.pixelSize: 13
                            focusPolicy: Qt.NoFocus
                            anchors.right: parent.right
                            anchors.rightMargin: 3
                            anchors.verticalCenter: parent.verticalCenter
                            width: 22
                            height: 22
                            leftPadding: 0
                            rightPadding: 0
                            visible: calcField.text.length > 0
                            text: "󰃢"
                            onClicked: {
                                root.expression = ""
                                calcField.forceActiveFocus()
                            }
                            ShellToolTip {
                                parent: searchClearButton
                                visible: searchClearButton.hovered
                                text: "Clear search text"
                            }
                        }
                    }

                    RowLayout {
                        visible: !root.dictionaryMode
                        Layout.fillWidth: true
                        spacing: 5 * root.widthScale
                        Text { text: "From"; color: "#94a3b8"; font.pixelSize: 11 }
                        ShellComboBox {
                            id: languageFrom
                            Layout.fillWidth: true
                            font.pixelSize: 10
                            model: root.languages
                            currentIndex: 0
                            onActiveFocusChanged: root.setInputFocus(languageFrom, activeFocus)
                        }
                        Text { text: "To"; color: "#94a3b8"; font.pixelSize: 11 }
                        ShellComboBox {
                            id: languageSelect
                            Layout.fillWidth: true
                            font.pixelSize: 10
                            model: root.languages
                            currentIndex: 1
                            onActiveFocusChanged: root.setInputFocus(languageSelect, activeFocus)
                        }
                        ShellButton {
                            id: swapLanguagesButton
                            focusPolicy: Qt.NoFocus
                            Layout.preferredWidth: 28
                            implicitHeight: 22
                            font.pixelSize: 12
                            text: "⇄"
                            onClicked: {
                                var sourceIndex = languageFrom.currentIndex
                                languageFrom.currentIndex = languageSelect.currentIndex
                                languageSelect.currentIndex = sourceIndex
                            }
                            ShellToolTip {
                                parent: swapLanguagesButton
                                visible: swapLanguagesButton.hovered
                                text: "Swap source and target languages"
                            }
                        }
                    }

                    RowLayout {
                        visible: !root.dictionaryMode
                        Layout.fillWidth: true
                        spacing: 5 * root.widthScale
                        Text { text: "Convert"; color: "#94a3b8"; font.pixelSize: 11 }
                        ShellComboBox {
                            id: convertCategory
                            Layout.fillWidth: true
                            Layout.preferredWidth: 125 * root.widthScale
                            Layout.minimumWidth: 0
                            font.pixelSize: 10
                            model: ["Currencies", "Length", "Weight", "Tech units", "Custom"]
                            onActivated: targetSelect.currentIndex = 0
                            onActiveFocusChanged: root.setInputFocus(convertCategory, activeFocus)
                        }
                        ShellComboBox {
                            id: targetSelect
                            Layout.fillWidth: true
                            Layout.preferredWidth: 125 * root.widthScale
                            Layout.minimumWidth: 0
                            font.pixelSize: 10
                            visible: convertCategory.currentIndex !== 4
                            model: root.targetOptions
                            currentIndex: 0
                            onActiveFocusChanged: root.setInputFocus(targetSelect, activeFocus)
                        }
                        ShellTextField {
                            id: customTarget
                            Layout.fillWidth: true
                            visible: convertCategory.currentIndex === 4
                            placeholderText: "Enter target unit or currency"
                            onAccepted: root.openWebConversion()
                            onActiveFocusChanged: root.setInputFocus(customTarget, activeFocus)
                        }
                    }

                    RowLayout {
                        visible: !root.dictionaryMode
                        Layout.fillWidth: true
                        spacing: 2
                        ShellButton {
                            id: searchButton
                            focusPolicy: Qt.NoFocus
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            implicitHeight: 25
                            font.pixelSize: 9
                            text: "S̲earch"
                            leftPadding: 3
                            rightPadding: 3
                            enabled: root.expression.trim().length > 0
                            accent: true
                            darkBorder: true
                            onClicked: root.openWebSearch()
                            ShellToolTip {
                                parent: searchButton
                                visible: searchButton.hovered
                                text: "Open a Google search in the browser (Ctrl+S)."
                            }
                        }
                        ShellButton {
                            id: defineButton
                            focusPolicy: Qt.NoFocus
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            implicitHeight: 25
                            font.pixelSize: 9
                            text: "D̲efine"
                            leftPadding: 3
                            rightPadding: 3
                            enabled: root.expression.trim().length > 0
                            accent: true
                            darkBorder: true
                            onClicked: root.searchDefinition()
                            ShellToolTip {
                                parent: defineButton
                                visible: defineButton.hovered
                                text: "Define the text in the selected source language (Ctrl+D)."
                            }
                        }
                        ShellButton {
                            id: translateButton
                            focusPolicy: Qt.NoFocus
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            implicitHeight: 25
                            font.pixelSize: 9
                            text: "T̲ranslate"
                            leftPadding: 3
                            rightPadding: 3
                            enabled: root.expression.trim().length > 0 &&
                                languageFrom.currentText !== languageSelect.currentText
                            accent: true
                            darkBorder: true
                            onClicked: root.openGoogleTranslation()
                            ShellToolTip {
                                parent: translateButton
                                visible: translateButton.hovered
                                text: "Open this translation in Google Translate (Ctrl+T)."
                            }
                        }
                        ShellButton {
                            focusPolicy: Qt.NoFocus
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            implicitHeight: 25
                            font.pixelSize: 9
                            text: "Co̲nvert"
                            leftPadding: 3
                            rightPadding: 3
                            enabled: root.hasUniversalUnit(root.expression)
                            accent: true
                            darkBorder: true
                            onClicked: root.openWebConversion()
                            ShellToolTip {
                                parent: parent
                                visible: parent.hovered
                                text: "Open this conversion in the browser (Ctrl+O)."
                            }
                        }
                        ShellButton {
                            focusPolicy: Qt.NoFocus
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            implicitHeight: 25
                            font.pixelSize: 9
                            text: "P̲rice"
                            leftPadding: 3
                            rightPadding: 3
                            enabled: root.expression.trim().length > 0
                            accent: true
                            darkBorder: true
                            onClicked: root.openWebSearch("current price")
                            ShellToolTip {
                                parent: parent
                                visible: parent.hovered
                                text: "Open the current price search in the browser (Ctrl+P)."
                            }
                        }
                        ShellButton {
                            focusPolicy: Qt.NoFocus
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            implicitHeight: 25
                            font.pixelSize: 9
                            text: "W̲eather"
                            leftPadding: 3
                            rightPadding: 3
                            enabled: true
                            accent: true
                            darkBorder: true
                            onClicked: root.searchWeather()
                            ShellToolTip {
                                parent: parent
                                visible: parent.hovered
                                text: "Show weather (Ctrl+W)."
                            }
                        }
                        ShellButton {
                            id: colorButton
                            focusPolicy: Qt.NoFocus
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            implicitHeight: 25
                            font.pixelSize: 9
                            text: "Col̲or"
                            enabled: root.expression.trim().length > 0
                            accent: true
                            darkBorder: true
                            onClicked: root.showDetectedColor()
                            ShellToolTip {
                                parent: colorButton
                                visible: colorButton.hovered
                                text: "Show detected color (Ctrl+L)."
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.dictionaryMode
                            ? ((root.weatherResult || root.dictionaryApiResult)
                                ? Math.min(Math.max(260, root.height - 220), resultColumn.implicitHeight + 16)
                                : Math.min(220, resultColumn.implicitHeight + 16))
                            : 42
                        radius: 7
                        color: "#161d2a"
                        border.color: "#2b364a"

                        RowLayout {
                            anchors.fill: parent
                            anchors.topMargin: 6
                            anchors.bottomMargin: 6
                            anchors.leftMargin: 6 * root.widthScale
                            anchors.rightMargin: 6 * root.widthScale
                            visible: !root.dictionaryMode
                            Item {
                                Layout.fillWidth: true
                                implicitHeight: calcResultText.implicitHeight
                                clip: true

                                Text {
                                    id: calcResultText
                                    width: parent.width
                                    text: root.calculationResult || (root.expression.length ? "Invalid expression" : "Enter an expression")
                                    color: root.calculationResult ? "#abc7ff" : "#8092ab"
                                    font.family: "JetBrainsMono Nerd Font Mono"
                                    font.pixelSize: 14
                                }

                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    anchors.right: parent.right
                                    width: 24
                                    visible: calcResultText.implicitWidth > calcResultText.width
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: "transparent" }
                                        GradientStop { position: 1.0; color: "#161d2a" }
                                    }
                                }
                            }
                            ShellButton {
                                font.pixelSize: 10
                                focusPolicy: Qt.NoFocus
                                text: "Copy"
                                enabled: !!root.calculationResult
                                onClicked: root.copyCalculation()
                            }
                        }

                        ColumnLayout {
                            id: resultColumn
                            anchors.fill: parent
                            anchors.topMargin: 8
                            anchors.bottomMargin: 8
                            anchors.leftMargin: 8 * root.widthScale
                            anchors.rightMargin: 8 * root.widthScale
                            spacing: 4
                            visible: root.dictionaryMode

                            Text {
                                Layout.fillWidth: true
                                text: root.statusText
                                visible: text.length > 0
                                color: "#c4ccda"
                                font.family: "JetBrainsMono Nerd Font Mono"
                                font.pixelSize: 11
                                wrapMode: Text.Wrap
                            }
                            Text {
                                Layout.fillWidth: true
                                text: root.googleResultTitle +
                                    (root.dictionaryApiResult && root.dictionaryPhonetic
                                        ? "  " + root.dictionaryPhonetic : "")
                                visible: text.length > 0
                                color: "#abc7ff"
                                font.family: "JetBrainsMono Nerd Font Mono"
                                font.pixelSize: 12
                                font.bold: true
                                wrapMode: Text.Wrap
                            }
                            Rectangle {
                                visible: root.colorResult
                                Layout.fillWidth: true
                                Layout.preferredHeight: 76
                                radius: 8
                                color: root.colorResult && root.detectedColor ? Qt.color(root.detectedColor) : "transparent"
                                border.color: "#607089"
                                border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: root.detectedColor.toUpperCase()
                                    color: {
                                        if (!root.colorResult || !root.detectedColor) return "#f5f7fb"
                                        var color = Qt.color(root.detectedColor)
                                        return color && color.valid &&
                                            (color.r * 0.299 + color.g * 0.587 + color.b * 0.114) > 0.55
                                            ? "#172033" : "#f5f7fb"
                                    }
                                    font.family: "JetBrainsMono Nerd Font Mono"
                                    font.pixelSize: 12
                                    font.bold: true
                                }
                            }
                            Item {
                                visible: root.dictionaryApiResult
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.min(definitionColumn.implicitHeight, Math.max(180, root.height - 260))

                                ScrollView {
                                    id: definitionScrollView
                                    anchors.fill: parent
                                    clip: true
                                    ScrollBar.vertical.policy: ScrollBar.AsNeeded

                                    ColumnLayout {
                                        id: definitionColumn
                                        width: definitionScrollView.availableWidth
                                        spacing: 7

                                        Repeater {
                                            model: root.dictionaryMeanings

                                            delegate: ColumnLayout {
                                                required property var modelData
                                                Layout.fillWidth: true
                                                spacing: 3

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: modelData.partOfSpeech
                                                    color: "#abc7ff"
                                                    font.family: "JetBrainsMono Nerd Font Mono"
                                                    font.pixelSize: 10
                                                    font.bold: true
                                                }

                                                Repeater {
                                                    model: modelData.definitions

                                                    delegate: ColumnLayout {
                                                        required property var modelData
                                                        Layout.fillWidth: true
                                                        spacing: 1

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: "• " + modelData.definition
                                                            color: "#e2e8f0"
                                                            font.family: "JetBrainsMono Nerd Font Mono"
                                                            font.pixelSize: 11
                                                            wrapMode: Text.Wrap
                                                        }

                                                        Text {
                                                            Layout.fillWidth: true
                                                            visible: modelData.example.length > 0
                                                            text: "  Example: “" + modelData.example + "”"
                                                            color: "#94a3b8"
                                                            font.family: "JetBrainsMono Nerd Font Mono"
                                                            font.pixelSize: 10
                                                            wrapMode: Text.Wrap
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                VerticalOverflowFade {
                                    target: definitionScrollView.contentItem
                                }
                            }
                            ShellButton {
                                font.pixelSize: 10
                                focusPolicy: Qt.NoFocus
                                visible: root.dictionaryApiResult && root.dictionarySourceUrl.length > 0
                                Layout.alignment: Qt.AlignRight
                                implicitHeight: 24
                                text: "Source"
                                onClicked: root.service.openUrlAndFocusBrowser(root.dictionarySourceUrl)
                                ShellToolTip {
                                    parent: parent
                                    visible: parent.hovered
                                    text: root.dictionarySourceUrl
                                }
                            }

                            Item {
                                visible: root.googleResultText.length > 0 && !root.weatherResult && !root.dictionaryApiResult
                                Layout.fillWidth: true
                                Layout.preferredHeight: 180

                                Flickable {
                                    id: googleAnswerFlickable
                                    anchors.fill: parent
                                    contentWidth: width
                                    contentHeight: Math.max(height, googleAnswerText.implicitHeight)
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds

                                    Text {
                                        id: googleAnswerText
                                        width: googleAnswerFlickable.width
                                        text: root.googleResultText
                                        color: "#e2e8f0"
                                        font.family: "JetBrainsMono Nerd Font Mono"
                                        font.pixelSize: 11
                                        textFormat: Text.PlainText
                                        wrapMode: Text.Wrap
                                    }

                                    ScrollBar.vertical: ScrollBar { }
                                }

                                VerticalOverflowFade {
                                    target: googleAnswerFlickable
                                }
                            }
                            Flickable {
                                id: weatherImageFlickable
                                visible: root.weatherResult && root.googleResultTitle.length > 0
                                Layout.fillWidth: true
                                Layout.preferredHeight: weatherImage.status === Image.Ready && weatherImage.sourceSize.height > 0
                                    ? weatherImage.height : 190
                                contentWidth: Math.max(width, weatherImage.width)
                                contentHeight: Math.max(height, weatherImage.height)
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                Image {
                                    id: weatherImage
                                    width: sourceSize.width > 0 ? sourceSize.width : weatherImageFlickable.width
                                    height: sourceSize.height > 0 ? sourceSize.height : 190
                                    source: weatherImageFlickable.visible ? root.weatherImageUrl : ""
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    cache: false
                                }

                                ScrollBar.vertical: ScrollBar { }
                                ScrollBar.horizontal: ScrollBar { }
                            }
                            ShellButton {
                                font.pixelSize: 10
                                visible: root.weatherResult && root.googleResultTitle.length > 0 &&
                                    weatherProcess.imageLocation.length > 0
                                Layout.alignment: Qt.AlignRight
                                implicitHeight: 24
                                text: "Show map"
                                onClicked: root.service.openUrlAndFocusBrowser(
                                    "https://www.google.com/maps/search/?api=1&query=" +
                                    encodeURIComponent(weatherProcess.imageLocation).replace(/%20/g, "+"))
                            }
                        }
                    }

                    GridLayout {
                        visible: !root.dictionaryMode
                        Layout.fillWidth: true
                        columns: 4
                        rowSpacing: 4
                        columnSpacing: 6 * root.widthScale

                        Repeater {
                            model: [
                                "sin(", "cos(", "tan(", "sqrt(",
                                "ln(", "log(", "asin(", "acos(",
                                "7", "8", "9", "/",
                                "4", "5", "6", "*",
                                "1", "2", "3", "-",
                                "0", ".", "pi", "+",
                                "(", ")", "!", "^",
                                "C", "⌫", "e", "="
                            ]

                            delegate: ShellButton {
                                required property string modelData
                                readonly property bool numberKey:
                                    /^[0-9.]$/.test(modelData) || modelData === "pi" || modelData === "e"
                                readonly property bool functionKey:
                                    ["sin(", "cos(", "tan(", "sqrt(", "ln(", "log(", "asin(", "acos("]
                                        .indexOf(modelData) >= 0
                                readonly property bool operatorKey:
                                    ["+", "-", "*", "/", "^", "!", "(", ")", "="]
                                        .indexOf(modelData) >= 0
                                focusPolicy: Qt.NoFocus
                                Layout.fillWidth: true
                                implicitHeight: 25
                                font.pixelSize: 10
                                text: modelData
                                enabled: modelData !== "=" || root.expression.trim().length > 0
                                accent: modelData === "="
                                contentItem: Text {
                                    text: parent.text
                                    color: !parent.enabled ? "#657188"
                                        : (parent.functionKey ? "#75baff"
                                            : (parent.operatorKey ? "#69db9a"
                                                : (parent.accent || parent.selected || parent.hovered
                                                    ? "#abc7ff" : "#dce5f2")))
                                    font: parent.font
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    elide: Text.ElideRight
                                }
                                background: Rectangle {
                                    radius: 6
                                    color: !parent.enabled ? "#161d2a"
                                        : (parent.down ? (parent.danger ? "#3b1e28" : "#1d2a3e")
                                        : (parent.hovered ? (parent.danger ? "#3b1e28" : "#273650")
                                        : (parent.accent || parent.selected ? "#22334f" : "#161d2a")))
                                    border.width: 1
                                    border.color: parent.numberKey ? "#111722"
                                        : (parent.functionKey
                                            ? "#000000"
                                            : (!parent.enabled ? "#222936"
                                                : ((parent.hovered || parent.down)
                                                    ? (parent.danger ? "#ff6b81" : "#abc7ff")
                                                    : (parent.accent || parent.selected ? "#5476a4" : "#2b364a"))))
                                }
                                onClicked: {
                                    if (modelData === "C") root.expression = ""
                                    else if (modelData === "⌫") root.expression = root.expression.slice(0, -1)
                                    else if (modelData === "=") root.calculate()
                                    else root.insertToken(modelData)
                                }
                            }
                        }
                    }

                    Text {
                        visible: !root.dictionaryMode
                        Layout.fillWidth: true
                        text: "Trig functions use degrees · ^ for powers · ! for factorial"
                        color: "#8290a7"
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 10
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                    }
                }

            }
        }
    }
}
