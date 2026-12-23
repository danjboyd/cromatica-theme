// Menu sets for the stress test. Shapes follow a classic GNUstep main menu: submenus plus
// top-level commands (Hide, Quit), cascades to three levels, and a long dynamic Services list.
const I = (label, key, x = {}) => ({ label, key, ...x });
const S = { sep: 1 };
const sub = (label, items) => ({ label, sub: items });

const EN = {
  info: { label: 'Info', items: [I('Info Panel…'), I('Preferences…', 'Ctrl+,'), S, I('Help', 'Ctrl+?')] },
  file: { label: 'File', items: [I('New Folder', 'Shift+Ctrl+N'), I('Open', 'Enter'), sub('Open With', [I('Text Editor'), I('Image Viewer'), I('Archive Manager'), S, I('Other Application…')]), S, I('Bookmark This Location', 'Ctrl+D'), I('Properties', 'Ctrl+I'), S, I('Close Window', 'Ctrl+W')] },
  document: { label: 'Document', items: [I('New', 'Ctrl+N'), I('Open…', 'Ctrl+O'), sub('Open Recent', [I('Quarterly report.odt'), I('Garden plan.svg'), I('Reading list.txt'), S, I('Clear Menu')]), S, I('Save', 'Ctrl+S'), I('Save As…', 'Shift+Ctrl+S'), I('Save All'), I('Revert to Saved'), S, I('Close', 'Ctrl+W'), S, I('Page Setup…'), I('Print…', 'Ctrl+P')] },
  edit: { label: 'Edit', items: [I('Undo', 'Ctrl+Z'), I('Redo', 'Shift+Ctrl+Z'), S, I('Cut', 'Ctrl+X'), I('Copy', 'Ctrl+C'), I('Paste', 'Ctrl+V'), I('Paste and Match Style', 'Shift+Ctrl+V'), I('Delete'), I('Select All', 'Ctrl+A'), S,
    sub('Find', [I('Find…', 'Ctrl+F'), I('Find Next', 'Ctrl+G'), I('Find Previous', 'Shift+Ctrl+G'), I('Use Selection for Find', 'Ctrl+E'), I('Jump to Selection', 'Ctrl+J')]),
    sub('Spelling', [I('Check Spelling', 'Ctrl+;'), I('Check While Typing', null, { checked: true })]), sub('Speech', [I('Start Speaking'), I('Stop Speaking')])] },
  find: { label: 'Find', items: [I('Find…', 'Ctrl+F'), I('Find and Replace…', 'Ctrl+H'), I('Find Next', 'Ctrl+G'), I('Find Previous', 'Shift+Ctrl+G'), S, I('Find in Project…', 'Shift+Ctrl+F')] },
  view: { label: 'View', items: [I('Show Toolbar', null, { checked: true }), I('Customise Toolbar…'), S, I('Zoom In', 'Ctrl++'), I('Zoom Out', 'Ctrl+-'), I('Actual Size', 'Ctrl+0'), S, I('Enter Full Screen', 'F11')] },
  go: { label: 'Go', items: [I('Back', 'Alt+Left'), I('Forward', 'Alt+Right'), I('Enclosing Folder', 'Alt+Up'), S, I('Home', 'Alt+Home'), I('Documents'), I('Downloads'), I('Trash')] },
  insert: { label: 'Insert', items: [I('Image…'), I('Table…'), I('Link…', 'Ctrl+K'), I('Date and Time'), S, I('Page Break', 'Ctrl+Enter'), I('Footnote')] },
  format: { label: 'Format', items: [
    sub('Font', [I('Show Fonts', 'Ctrl+T'), I('Bold', 'Ctrl+B'), I('Italic', 'Ctrl+I'), I('Underline', 'Ctrl+U'), S, I('Bigger', 'Ctrl++'), I('Smaller', 'Ctrl+-'), S,
      sub('Kern', [I('Use Default'), I('Use None'), I('Tighten'), I('Loosen')]), sub('Ligatures', [I('Use Default'), I('Use None'), I('Use All')])]),
    sub('Text', [I('Align Left', 'Ctrl+{'), I('Center', 'Ctrl+|'), I('Justify'), I('Align Right', 'Ctrl+}'), S, I('Show Ruler')]), S, I('Make Plain Text', 'Shift+Ctrl+T'), I('Allow Hyphenation')] },
  table: { label: 'Table', items: [I('Insert Row'), I('Insert Column'), I('Delete Row'), I('Delete Column'), S, I('Merge Cells'), I('Split Cell'), S, I('Sort…')] },
  tools: { label: 'Tools', items: [I('Word Count'), I('Statistics…'), S, sub('Macros', [I('Record'), I('Stop Recording'), I('Run…')])] },
  build: { label: 'Build', items: [I('Build', 'Ctrl+B'), I('Clean'), I('Run', 'Ctrl+R'), I('Profile')] },
  debug: { label: 'Debug', items: [I('Toggle Breakpoint', 'F9'), I('Step Over', 'F10'), I('Step Into', 'F11'), I('Continue', 'F5'), S, I('Add Watch…')] },
  windows: { label: 'Windows', items: [I('Arrange in Front'), I('Miniaturise Window', 'Ctrl+M'), I('Close Window', 'Ctrl+W'), S, I('Quarterly report.odt', null, { checked: true }), I('Reading list.txt')] },
  services: { label: 'Services', items: [
    sub('Calculator', [I('Evaluate Selection')]), sub('Dictionary', [I('Look Up Selection')]), sub('GNUMail', [I('Mail Selection'), I('Mail File')]),
    sub('TextEdit', [I('Open Selection'), I('Open File')]), sub('Terminal', [I('Run Command'), I('Open Window Here')]), sub('ImageViewer', [I('Open Image')]),
    sub('Archive', [I('Compress'), I('Extract Here')]), sub('Grab', [I('Capture Screen'), I('Capture Selection')]), sub('Translate', [I('To English'), I('To German'), I('To Italian')]),
    sub('Notes', [I('Make Note from Selection')]), sub('Reminders', [I('Remind Me About This')]), sub('Search', [I('Search Web for Selection')]), sub('Spelling', [I('Check Document')]),
    sub('PDF', [I('Make PDF from Selection')]), sub('Web Browser', [I('Open URL')])] },
  help: { label: 'Help', items: [I('App Help', 'F1'), I('Keyboard Shortcuts', 'Ctrl+?'), I('Release Notes'), S, I('About')] },
};
const CMD_EN = [I('Hide', 'Ctrl+H'), I('Quit', 'Ctrl+Q')];

const DE = {
  info: { label: 'Info', items: [I('Info-Fenster…'), I('Einstellungen…', 'Strg+,'), S, I('Hilfe', 'Strg+?')] },
  document: { label: 'Dokument', items: [I('Neu', 'Strg+N'), I('Öffnen…', 'Strg+O'), sub('Zuletzt geöffnet', [I('Quartalsbericht.odt'), I('Gartenplan.svg'), S, I('Menü leeren')]), S, I('Speichern', 'Strg+S'), I('Speichern unter…', 'Umschalt+Strg+S'), I('Alle speichern'), I('Auf gespeicherte Version zurücksetzen'), S, I('Schließen', 'Strg+W'), S, I('Seite einrichten…'), I('Drucken…', 'Strg+P')] },
  edit: { label: 'Bearbeiten', items: [I('Widerrufen', 'Strg+Z'), I('Wiederholen', 'Umschalt+Strg+Z'), S, I('Ausschneiden', 'Strg+X'), I('Kopieren', 'Strg+C'), I('Einsetzen', 'Strg+V'), I('Einsetzen und Stil anpassen', 'Umschalt+Strg+V'), I('Löschen'), I('Alles auswählen', 'Strg+A'), S,
    sub('Suchen', [I('Suchen…', 'Strg+F'), I('Weitersuchen', 'Strg+G'), I('Rückwärts suchen', 'Umschalt+Strg+G'), I('Auswahl für Suche verwenden', 'Strg+E')]), sub('Rechtschreibung', [I('Rechtschreibung prüfen'), I('Während der Eingabe prüfen', null, { checked: true })])] },
  format: { label: 'Format', items: [sub('Schrift', [I('Schriften einblenden', 'Strg+T'), I('Fett', 'Strg+B'), I('Kursiv', 'Strg+I'), I('Unterstrichen', 'Strg+U'), S, I('Größer'), I('Kleiner'), S, sub('Unterschneidung', [I('Standard verwenden'), I('Keine'), I('Enger'), I('Weiter')])]),
    sub('Text', [I('Linksbündig'), I('Zentriert'), I('Blocksatz'), I('Rechtsbündig'), S, I('Lineal einblenden')]), S, I('In reinen Text umwandeln'), I('Silbentrennung erlauben')] },
  view: { label: 'Darstellung', items: [I('Symbolleiste einblenden', null, { checked: true }), I('Symbolleiste anpassen…'), S, I('Vergrößern', 'Strg++'), I('Verkleinern', 'Strg+-'), I('Originalgröße', 'Strg+0'), S, I('Vollbildmodus', 'F11')] },
  tools: { label: 'Werkzeuge', items: [I('Wörter zählen'), I('Statistik…'), S, sub('Makros', [I('Aufzeichnen'), I('Aufzeichnung beenden'), I('Ausführen…')])] },
  windows: { label: 'Fenster', items: [I('Alle nach vorne bringen'), I('Fenster minimieren', 'Strg+M'), I('Fenster schließen', 'Strg+W'), S, I('Quartalsbericht.odt', null, { checked: true })] },
  services: { label: 'Dienste', items: EN.services.items },
  help: { label: 'Hilfe', items: [I('Programmhilfe', 'F1'), I('Tastenkürzel', 'Strg+?'), I('Versionshinweise'), S, I('Über')] },
};
const CMD_DE = [I('Ausblenden', 'Strg+H'), I('Beenden', 'Strg+Q')];

const SCENARIOS = [
  { id: 'five', name: '5 menus', note: 'Files today: File, Edit, View, Go, Help, plus Hide and Quit.', app: 'Files', win: 600, menus: ['file', 'edit', 'view', 'go', 'help'].map(k => EN[k]), cmds: CMD_EN, more: 'More' },
  { id: 'nine', name: '9 menus', note: 'A classic GNUstep document app: Info, Document, Edit, Format, View, Tools, Windows, Services, Help, plus Hide and Quit.', app: 'Scribe', win: 600, menus: ['info', 'document', 'edit', 'format', 'view', 'tools', 'windows', 'services', 'help'].map(k => EN[k]), cmds: CMD_EN, more: 'More' },
  { id: 'fourteen', name: '14 menus', note: 'A dense app, such as a development environment, with fourteen submenus.', app: 'Workbench', win: 600, menus: ['info', 'document', 'edit', 'find', 'view', 'insert', 'format', 'table', 'tools', 'build', 'debug', 'windows', 'services', 'help'].map(k => EN[k]), cmds: CMD_EN, more: 'More' },
  { id: 'german', name: '9 menus in German', note: 'The classic app translated. German menu names and items run about a third longer.', app: 'Scribe', win: 600, menus: ['info', 'document', 'edit', 'format', 'view', 'tools', 'windows', 'services', 'help'].map(k => DE[k]), cmds: CMD_DE, more: 'Mehr' },
  { id: 'narrow', name: '9 menus, narrow window', note: 'The classic app in a 400pt window, where menus must stay on screen and cascades flip.', app: 'Scribe', win: 400, menus: ['info', 'document', 'edit', 'format', 'view', 'tools', 'windows', 'services', 'help'].map(k => EN[k]), cmds: CMD_EN, more: 'More' },
];
