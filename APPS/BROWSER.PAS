{ @author: Sylvain Maltais (support@gladir.com)
  @created: 2026
  @website(https://www.gladir.com/pasdows95)
  @abstract(Target: WPC -CW32)
  @description: BROWSER - Navigateur Web de Pasdows 95 (Win32) : HTML,
                CSS, JavaScript, images GIF, PNG, JPEG et BMP,
                formulaires, signets, historique, code source, codes QR,
                outils de developpement F12 (a la Firebug), HTTP et
                HTTPS par WININET.
}

Program BROWSER;

{$APPTYPE GUI}
{$R-,S-,I-}
{$M 8388608}

{ Compilation : WPC -CW32 APPS\BROWSER.PAS BROWSER.EXE

  Portage pour Pasdows 95 du navigateur de Presentation Manager
  BROWSER.PAS du projet OS2-0 (lui-meme adapte du BROWSER.PAS de
  DEV-COOLS). Le moteur est inchange : source HTML, analyseur qui
  construit un arbre de noeuds, feuilles de style, JavaScript, liste
  d'affichage, decodeurs d'images, codes QR. Seules les API d'OS/2 ont
  ete remplacees par celles de Windows 95 :

  - PMWIN -> USER32 : fenetre principale (classe PasdowsBrowser) avec
    une vraie barre de menus (CreateMenu, AppendMenuA, CheckMenuItem),
    controles de Windows 95 : champ Adresse (EDIT sous-classe), bouton
    Aller (BUTTON), barre de defilement (SCROLLBAR), listes (LISTBOX) des
    boites Signets et Historique, boites de message (MessageBoxA), menu
    contextuel (TrackPopupMenu), presse-papiers (CF_TEXT), minuteur
    (SetTimer) ; coordonnees de Windows (origine en haut a gauche) ;
  - PMGPI -> GDI32 : rectangles pleins (ExtTextOutA ETO_OPAQUE), traits,
    texte en trois tailles (CreateFontA : 8x16, 12x24, 16x32), images
    par StretchDIBits (DIB de 24 bits) ; les icones de la barre d'outils
    sont des DIB dessinees par le programme (SetDIBitsToDevice), grisees
    en relief comme celles de Windows 95 quand le bouton est inactif ;
  - DOSCALLS -> KERNEL32 : memoire (VirtualAlloc), fichiers (CreateFileA,
    ReadFile, WriteFile), fil de chargement (CreateThread), date et
    heure (GetLocalTime), variables d'environnement
    (GetEnvironmentVariableA), trace (OutputDebugStringA) ;
  - PMMERGE (OS2.INI) -> BROWSER.INI (GetPrivateProfileStringA,
    WritePrivateProfileStringA) : signets, page d'accueil, proxy, images ;
  - TCPIP32 -> WININET : InternetOpenA, InternetConnectA,
    HttpOpenRequestA, HttpSendRequestA, HttpQueryInfoA,
    InternetReadFile. HTTPS est pris en charge directement (TLS 1.2 du
    noyau de Pasdows, INTERNET_FLAG_SECURE), sans proxy ; le proxy HTTP
    reste possible (Options - Proxy, ou SET HTTP_PROXY=hote:port), y
    compris pour https:// (tunnel CONNECT).

  Toutes les fonctions de la version d'OS/2 sont conservees :
  - HTML : titres, paragraphes, listes, tableaux, formulaires (GET et
    POST), liens, ancres, polices, couleurs, <meta refresh> ;
  - feuilles de style (<style>, <link>, style=) ;
  - JavaScript (sous-ensemble d'ECMAScript 5 et 6) : DOM, evenements,
    setTimeout / setInterval, alert, confirm, console ;
  - images GIF, PNG, JPEG et BMP (Affichage - Charger les images) ;
  - Precedent, Suivant, Arreter, Actualiser, Accueil, historique (menu
    Aller), signets (ajouter, gerer), page d'accueil, proxy ;
  - code source colore et numerote (view-source:, Ctrl+U) ;
  - codes QR (versions 1 a 10) de la page ou d'un lien ;
  - menu contextuel de la page (bouton droit, Maj+F10) ;
  - Enregistrer la page sous, Ouvrir un fichier ;
  - outils de developpement (F12) : Inspecteur, Debogueur, Editeur de
    style, Console, Reseau ;
  - redessin partiel (seules les zones changees par un script sont
    redessinees) ; barre d'etat ; globe anime pendant le chargement.

  SET BROWSER_TRACE=1 envoie les etapes du chargement a
  OutputDebugStringA (journal du noyau). }

Const
  { --- messages, styles et constantes de Win32 --- }
  WM_CREATE = $0001; WM_DESTROY = $0002; WM_SIZE = $0005;
  WM_SETFOCUS = $0007; WM_KILLFOCUS = $0008; WM_PAINT = $000F;
  WM_CLOSE = $0010; WM_ERASEBKGND = $0014;
  WM_KEYDOWN = $0100; WM_KEYUP = $0101; WM_CHAR = $0102;
  WM_SYSKEYDOWN = $0104; WM_COMMAND = $0111; WM_TIMER = $0113;
  WM_HSCROLL = $0114; WM_VSCROLL = $0115;
  WM_MOUSEMOVE = $0200; WM_LBUTTONDOWN = $0201; WM_LBUTTONUP = $0202;
  WM_LBUTTONDBLCLK = $0203; WM_RBUTTONDOWN = $0204; WM_RBUTTONUP = $0205;
  WM_MOUSEWHEEL = $020A; WM_USER = $0400;
  WS_OVERLAPPEDWINDOW = $00CF0000; WS_CHILD = $40000000;
  WS_VISIBLE = $10000000; WS_BORDER = $00800000; WS_TABSTOP = $00010000;
  WS_CLIPCHILDREN = $02000000; WS_POPUP = LongInt($80000000);
  WS_CAPTION = $00C00000; WS_SYSMENU = $00080000;
  WS_EX_DLGMODALFRAME = 1;
  CS_VREDRAW = 1; CS_HREDRAW = 2; CS_DBLCLKS = 8;
  BS_PUSHBUTTON = 0; BS_DEFPUSHBUTTON = 1; ES_AUTOHSCROLL = $80;
  SBS_VERT = 1; LBS_NOTIFY = 1;
  EM_SETSEL = $00B1; EM_LIMITTEXT = $00C5;
  LB_ADDSTRING = $0180; LB_RESETCONTENT = $0184; LB_SETCURSEL = $0186;
  LB_GETCURSEL = $0188;
  LBN_DBLCLK = 2;
  SB_LINEUP = 0; SB_LINEDOWN = 1; SB_PAGEUP = 2; SB_PAGEDOWN = 3;
  SB_THUMBPOSITION = 4; SB_THUMBTRACK = 5; SB_CTL = 2;
  MF_STRING = 0; MF_GRAYED = 1; MF_DISABLED = 2; MF_CHECKED = 8;
  MF_POPUP = $10; MF_SEPARATOR = $800; MF_BYCOMMAND = 0;
  TPM_RETURNCMD = $0100;
  MB_OK = 0; MB_OKCANCEL = 1; MB_YESNO = 4; MB_ICONERROR = $10;
  MB_ICONQUESTION = $20; MB_ICONWARNING = $30; MB_ICONINFORMATION = $40;
  IDOK = 1; IDCANCEL = 2; IDYES = 6;
  VK_BACK = $08; VK_TAB = $09; VK_RETURN = $0D; VK_SHIFT = $10;
  VK_CONTROL = $11; VK_MENU = $12; VK_ESCAPE = $1B; VK_SPACE = $20;
  VK_PRIOR = $21; VK_NEXT = $22; VK_END = $23; VK_HOME = $24;
  VK_LEFT = $25; VK_UP = $26; VK_RIGHT = $27; VK_DOWN = $28;
  VK_DELETE = $2E; VK_F1 = $70; VK_F5 = $74; VK_F10 = $79; VK_F12 = $7B;
  IDC_ARROW = 32512; IDC_IBEAM = 32513; IDC_WAIT = 32514;
  IDC_HAND = 32649;
  SM_CXSCREEN = 0; SM_CYSCREEN = 1;
  GWL_WNDPROC = -4;
  CF_TEXT = 1; GMEM_MOVEABLE = 2;
  ETO_OPAQUE = 2; TRANSPARENT = 1; DIB_RGB_COLORS = 0; SRCCOPY = $00CC0020;
  SRCAND = $008800C6; SRCPAINT = $00EE0086;
  MEM_COMMIT = $1000; MEM_RESERVE = $2000; PAGE_READWRITE = 4;
  GENERIC_READ = LongInt($80000000); GENERIC_WRITE = $40000000;
  OPEN_EXISTING = 3; CREATE_ALWAYS = 2; INVALID_HANDLE = -1;
  INTERNET_OPEN_TYPE_PRECONFIG = 0; INTERNET_OPEN_TYPE_PROXY = 3;
  INTERNET_FLAG_RELOAD = LongInt($80000000);
  INTERNET_FLAG_SECURE = $00800000;
  INTERNET_FLAG_NO_AUTO_REDIRECT = $00200000;
  INTERNET_FLAG_NO_CACHE_WRITE = $04000000;
  HTTP_QUERY_CONTENT_TYPE = 1; HTTP_QUERY_STATUS_CODE = 19;
  HTTP_QUERY_LOCATION = 33;
  INTERNET_SERVICE_HTTP = 3;
  WM_PAGEDONE = WM_USER + 1;
  MB_INFORMATION = MB_ICONINFORMATION; MB_WARNING = MB_ICONWARNING;
  MB_ERROR = MB_ICONERROR; MB_QUERY = MB_ICONQUESTION;


  { --- commandes --- }
  CM_OPENURL = 101; CM_OPENFILE = 102; CM_SAVE = 103; CM_QUIT = 104;
  CM_BACK = 111; CM_FORWARD = 112; CM_RELOAD = 113; CM_STOP = 114; CM_HOME = 115;
  CM_SOURCE = 121; CM_IMAGES = 122; CM_BIGFONT = 123;
  CM_ADDMARK = 131; CM_MARKS = 132;
  CM_SETHOME = 141; CM_PROXY = 142;
  CM_HELP = 151; CM_ABOUT = 152;
  CM_QR = 161; CM_DEVTOOLS = 162; CM_OPENLINK = 163; CM_QRLINK = 164; CM_COPYLINK = 165; CM_INSPECT = 166;
  CM_HIST0 = 300;                     { 300..315 : pages de l'historique (menu Aller) }
  ID_URL = 10; ID_GO = 11; ID_VSCROLL = 12; ID_VIEW = 13;
  ID_DOK = 1; ID_DCANCEL = 2; ID_DEF = 20; ID_DLIST = 21; ID_DDEL = 22;

  { --- limites (corrections de robustesse) --- }
  HTTP_UA = 'Mozilla/4.0 (compatible; MSIE 4.0; Windows 95; Pasdows 95 Navigateur Web 1.0)';
  REFRESH_MAX = 20;                { <meta refresh> enchaines au plus (anti-boucle) }
  ARENA_SIZE = 12582912;          { 12 Mo par page : arbre, textes, mise en page, images }
  SRC_MAX = 4194304;              { corps de reponse : 4 Mo au plus }
  MAX_DEPTH = 60;                 { profondeur de l'arbre HTML }
  MAX_REDIRECT = 8;
  MAX_HIST = 64;
  MAX_MARKS = 64;
  MAX_LINKS = 2000;
  MAX_FORMS = 64;
  MAX_CTRLS = 400;
  MAX_IMGS = 200;
  MAX_COLS = 40;
  MAX_CSS = 2500;
  HIST_MENU = 16;

  { --- types de noeuds et balises (memes valeurs que le navigateur
    d'origine) --- }
  NODE_ELEM = 1; NODE_TEXT = 2; NODE_COMMENT = 3;
  TAG_HTML = 1; TAG_HEAD = 2; TAG_BODY = 3; TAG_DIV = 4; TAG_SPAN = 5; TAG_SECTION = 6; TAG_ARTICLE = 7;
  TAG_NAV = 8; TAG_ASIDE = 9; TAG_HEADER = 10; TAG_FOOTER = 11; TAG_MAIN = 12;
  TAG_H1 = 20; TAG_H2 = 21; TAG_H3 = 22; TAG_H4 = 23; TAG_H5 = 24; TAG_H6 = 25;
  TAG_P = 30; TAG_BR = 31; TAG_HR = 32; TAG_STRONG = 33; TAG_B = 34; TAG_EM = 35; TAG_I = 36;
  TAG_U = 37; TAG_S = 38; TAG_STRIKE = 39; TAG_DEL = 40; TAG_INS = 41; TAG_SUB = 42; TAG_SUP = 43;
  TAG_SMALL = 44; TAG_BIG = 45; TAG_MARK = 46; TAG_ABBR = 47; TAG_CITE = 48; TAG_DFN = 49;
  TAG_CODE = 50; TAG_PRE = 51; TAG_KBD = 52; TAG_SAMP = 53; TAG_VAR = 54; TAG_Q = 55;
  TAG_BLOCKQUOTE = 56; TAG_FONT = 57;
  TAG_A = 60; TAG_IMG = 61; TAG_AUDIO = 62; TAG_VIDEO = 63; TAG_EMBED = 66; TAG_OBJECT = 67;
  TAG_IFRAME = 69; TAG_CANVAS = 70; TAG_SVG = 71; TAG_PICTURE = 72; TAG_FIGURE = 73; TAG_FIGCAPTION = 74;
  TAG_UL = 80; TAG_OL = 81; TAG_LI = 82; TAG_DL = 83; TAG_DT = 84; TAG_DD = 85; TAG_MENU = 86;
  TAG_TABLE = 90; TAG_TR = 91; TAG_TD = 92; TAG_TH = 93; TAG_THEAD = 94; TAG_TBODY = 95;
  TAG_TFOOT = 96; TAG_CAPTION = 97; TAG_COLGROUP = 98; TAG_COL = 99;
  TAG_FORM = 100; TAG_INPUT = 101; TAG_BUTTON = 102; TAG_SELECT = 103; TAG_OPTION = 104;
  TAG_OPTGROUP = 105; TAG_TEXTAREA = 106; TAG_LABEL = 107; TAG_FIELDSET = 108; TAG_LEGEND = 109;
  TAG_TITLE = 120; TAG_META = 121; TAG_LINK = 122; TAG_STYLE = 123; TAG_SCRIPT = 124;
  TAG_NOSCRIPT = 125; TAG_BASE = 126; TAG_TEMPLATE = 127;
  TAG_ADDRESS = 130; TAG_TIME = 131; TAG_DETAILS = 133; TAG_SUMMARY = 134; TAG_DIALOG = 135;
  TAG_WBR = 150; TAG_MAP = 153; TAG_AREA = 154; TAG_CENTER = 155;
  TAG_UNKNOWN = 255;

  { --- liste d'affichage --- }
  OP_TEXT = 1; OP_RECT = 2; OP_FRAME = 3; OP_LINE = 4; OP_IMAGE = 5; OP_CTRL = 6; OP_BULLET = 7;
  OP_BGIMG = 8; OP_CLIP = 9; OP_UNCLIP = 10; OP_GROUP = 11;   { fond en image, decoupage, inline-block }

  { styles du texte }
  ST_BOLD = 1; ST_ITALIC = 2; ST_UNDER = 4; ST_STRIKE = 8; ST_MONO = 16;

  { types de controles de formulaire }
  CT_TEXT = 1; CT_PASSWORD = 2; CT_SUBMIT = 3; CT_CHECK = 4; CT_RADIO = 5; CT_SELECT = 6;
  CT_TEXTAREA = 7; CT_HIDDEN = 8; CT_BUTTON = 9; CT_RESET = 10; CT_IMAGE = 11;

Type
  PLong = ^LongInt;
  TIp4 = Array[0..3] Of Byte;
  PByteP = ^Byte;
  PAttr = ^TAttr;
  PNode = ^TNode;
  TAttr = Record
    Name : String[31];
    Val, VLen : LongInt;          { valeur dans l'arene }
    Next : PAttr;
  End;
  TNode = Record
    Kind, Tag : Byte;
    Name : String[23];
    Txt, TLen : LongInt;          { texte (noeud texte) dans l'arene }
    Attr : PAttr;
    First, Last, Next, Parent : PNode;
    Css : LongInt;                { style calcule (adresse dans l'arene) ou 0 }
    Aux : LongInt;                { controle de formulaire ou image (indice + 1) }
    MinW, MaxW, MGen : LongInt;   { largeurs mesurees (tableaux), generation }
  End;

  { style d'un element : proprietes reconnues des feuilles de style }
  PStyle = ^TStyle;
  TStyle = Record
    Color, Back : LongInt;        { -1 : herite / transparent }
    Display : Byte;               { 0 herite, 1 none, 2 block, 3 inline }
    Align : Byte;                 { 0, 1 gauche, 2 centre, 3 droite }
    Bold, Italic, Under : Byte;   { 0 herite, 1 oui, 2 non }
    Size : Byte;                  { 0 herite, sinon 1 a 7 (comme <font size>) }
    Width : LongInt;              { 0 ou largeur en pels }
    { marges et retraits (margin, padding) en pels ; -1 : non precise }
    MarT, MarR, MarB, MarL, PadT, PadR, PadB, PadL : LongInt;
    { boite CSS 2 : hauteur, largeur (WPm/10000 du conteneur + WPx),
      genre d'affichage (1 normal, 2 table, 3 table-row, 4 table-cell,
      5 inline-block), position, flottant, debordement, visibilite }
    HasH, HasW, HasMaxW, DKind, PosK, FloatK, OverK, InvisK, NoWrapK, AutoL, AutoR : Byte;
    Height, MinH, WPm, WPx, MaxPm, MaxPx : LongInt;
    PTop, PLeft, PRight, PBot : LongInt;      { UNSET : non precise }
    { fond : image (adresse de l'url ; -1 none), indice + 1, repetition
      (1 repeat, 2 repeat-x, 3 repeat-y, 4 no-repeat), position }
    BImg, BImgI, BPx, BPy : LongInt;
    BRep, HasBPos : Byte;
    { bordures haut, droite, bas, gauche : epaisseur et couleur (-1) }
    BW, BC : Array[0..3] Of LongInt;
  End;

  { operation de la liste d'affichage (dans l'arene) }
  POp = ^TOp;
  TOp = Record
    Kind : Byte;
    Style, Size : Byte;
    X, Y, W, H : LongInt;
    Color, Back : LongInt;
    Data, Len : LongInt;          { texte, image ou controle }
    Link : LongInt;               { lien (0 aucun) }
    Elem : PNode;                 { element du DOM (evenements, inspecteur) }
    Next : POp;
  End;

Var
  Dummy : LongInt;
  NameZ, NameZ2, NameZ3, TxtBuf : Array[0..1023] Of Byte;
  MainWnd : LongInt;              { fenetre principale (boites de message) }

{ ==================================================================== }
{ API de Windows 95 (USER32, GDI32, KERNEL32, WININET)                  }
{ ==================================================================== }

Function RegisterClassA(P : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'RegisterClassA';
Function CreateWindowExA(Ex, Cls, Title, Style, X, Y, W, H, Par, Menu,
  Inst, Param : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'CreateWindowExA';
Function DestroyWindow(H : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'DestroyWindow';
Function ShowWindow(H, N : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'ShowWindow';
Function UpdateWindow(H : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'UpdateWindow';
Function DefWindowProcA(H, M, W, L : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'DefWindowProcA';
Function CallWindowProcA(P, H, M, W, L : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'CallWindowProcA';
Function SetWindowLongA(H, I, V : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'SetWindowLongA';
Function GetMessageA(P, H, A, B : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'GetMessageA';
Function TranslateMessage(P : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'TranslateMessage';
Function DispatchMessageA(P : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'DispatchMessageA';
Procedure PostQuitMessage(C : LongInt); stdcall;
  external 'user32.dll' name 'PostQuitMessage';
Function PostMessageA(H, M, W, L : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'PostMessageA';
Function SendMessageA(H, M, W, L : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'SendMessageA';
Function BeginPaint(H, P : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'BeginPaint';
Function EndPaint(H, P : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'EndPaint';
Function InvalidateRect(H, P, E : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'InvalidateRect';
Function GetClientRect(H, P : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'GetClientRect';
Function MoveWindow(H, X, Y, W, Hh, R : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'MoveWindow';
Function SetWindowTextA(H, S : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'SetWindowTextA';
Function GetWindowTextA(H, S, N : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'GetWindowTextA';
Function SetFocus(H : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'SetFocus';
Function GetFocus : LongInt; stdcall;
  external 'user32.dll' name 'GetFocus';
Function EnableWindow(H, E : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'EnableWindow';
Function SetTimer(H, Id, Ms, P : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'SetTimer';
Function KillTimer(H, Id : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'KillTimer';
Function MessageBoxA(H, T, C, F : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'MessageBoxA';
Function CreateMenu : LongInt; stdcall;
  external 'user32.dll' name 'CreateMenu';
Function CreatePopupMenu : LongInt; stdcall;
  external 'user32.dll' name 'CreatePopupMenu';
Function AppendMenuA(H, F, Id, S : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'AppendMenuA';
Function SetMenu(H, M : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'SetMenu';
Function DestroyMenu(H : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'DestroyMenu';
Function CheckMenuItem(H, Id, F : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'CheckMenuItem';
Function TrackPopupMenu(H, F, X, Y, R, W, P : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'TrackPopupMenu';
Function ClientToScreen(H, P : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'ClientToScreen';
Function GetSystemMetrics(I : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'GetSystemMetrics';
Function LoadCursorA(I, N : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'LoadCursorA';
Function SetCursor(C : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'SetCursor';
Function SetCapture(H : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'SetCapture';
Function ReleaseCapture : LongInt; stdcall;
  external 'user32.dll' name 'ReleaseCapture';
Function GetKeyState(K : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'GetKeyState';
Function SetScrollRange(H, B, Mn, Mx, R : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'SetScrollRange';
Function SetScrollPos(H, B, P, R : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'SetScrollPos';
Function OpenClipboard(H : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'OpenClipboard';
Function EmptyClipboard : LongInt; stdcall;
  external 'user32.dll' name 'EmptyClipboard';
Function SetClipboardData(F, H : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'SetClipboardData';
Function CloseClipboard : LongInt; stdcall;
  external 'user32.dll' name 'CloseClipboard';
Function GetModuleHandleA(P : LongInt) : LongInt; stdcall;
  external 'kernel32.dll' name 'GetModuleHandleA';

Function CreateFontA(H, W, E, O, Wt, It, Un, St, Cs, Op, Cp, Q, Pf,
  Face : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'CreateFontA';
Function CreatePen(S, W, C : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'CreatePen';
Function SelectObject(D, O : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'SelectObject';
Function DeleteObject(O : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'DeleteObject';
Function MoveToEx(D, X, Y, P : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'MoveToEx';
Function LineTo(D, X, Y : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'LineTo';
Function TextOutA(D, X, Y, S, N : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'TextOutA';
Function ExtTextOutA(D, X, Y, O, R, S, N, Dx : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'ExtTextOutA';
Function SetTextColor(D, C : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'SetTextColor';
Function SetBkColor(D, C : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'SetBkColor';
Function SetBkMode(D, M : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'SetBkMode';
Function SaveDC(D : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'SaveDC';
Function RestoreDC(D, N : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'RestoreDC';
Function IntersectClipRect(D, L, T, R, B : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'IntersectClipRect';
Function StretchDIBits(D, X, Y, W, H, SX, SY, SW, SH, B, I, U,
  R : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'StretchDIBits';
Function SetDIBitsToDevice(D, X, Y, W, H, SX, SY, St, N, B, I,
  U : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'SetDIBitsToDevice';

Function VirtualAlloc(A, N, T, P : LongInt) : LongInt; stdcall;
  external 'kernel32.dll' name 'VirtualAlloc';
Function CreateThread(S, St, F, P, Fl, Id : LongInt) : LongInt; stdcall;
  external 'kernel32.dll' name 'CreateThread';
Function CloseHandle(H : LongInt) : LongInt; stdcall;
  external 'kernel32.dll' name 'CloseHandle';
Function CreateFileA(N, A, S, Sc, D, F, T : LongInt) : LongInt; stdcall;
  external 'kernel32.dll' name 'CreateFileA';
Function ReadFile(H, B, N, R, O : LongInt) : LongInt; stdcall;
  external 'kernel32.dll' name 'ReadFile';
Function WriteFile(H, B, N, W, O : LongInt) : LongInt; stdcall;
  external 'kernel32.dll' name 'WriteFile';
Function GetEnvironmentVariableA(N, B, S : LongInt) : LongInt; stdcall;
  external 'kernel32.dll' name 'GetEnvironmentVariableA';
Procedure GetLocalTime(P : LongInt); stdcall;
  external 'kernel32.dll' name 'GetLocalTime';
Procedure OutputDebugStringA(P : LongInt); stdcall;
  external 'kernel32.dll' name 'OutputDebugStringA';
Function GetLastError : LongInt; stdcall;
  external 'kernel32.dll' name 'GetLastError';
Function GlobalAlloc(F, N : LongInt) : LongInt; stdcall;
  external 'kernel32.dll' name 'GlobalAlloc';
Function GlobalLock(H : LongInt) : LongInt; stdcall;
  external 'kernel32.dll' name 'GlobalLock';
Function GlobalUnlock(H : LongInt) : LongInt; stdcall;
  external 'kernel32.dll' name 'GlobalUnlock';
Function KTicks : LongInt; stdcall;
  external 'kernel32.dll' name 'GetTickCount';
Function GetPrivateProfileStringA(A, K, D, B, N, F : LongInt) : LongInt;
  stdcall; external 'kernel32.dll' name 'GetPrivateProfileStringA';
Function WritePrivateProfileStringA(A, K, V, F : LongInt) : LongInt;
  stdcall; external 'kernel32.dll' name 'WritePrivateProfileStringA';
Procedure ExitProcess(C : LongInt); stdcall;
  external 'kernel32.dll' name 'ExitProcess';

Function InternetOpenA(A, T, P, B, F : LongInt) : LongInt; stdcall;
  external 'wininet.dll' name 'InternetOpenA';
Function InternetConnectA(H, S, P, U, W, Sv, F, C : LongInt) : LongInt;
  stdcall; external 'wininet.dll' name 'InternetConnectA';
Function HttpOpenRequestA(H, V, O, Vr, R, A, F, C : LongInt) : LongInt;
  stdcall; external 'wininet.dll' name 'HttpOpenRequestA';
Function HttpSendRequestA(H, Hd, Hl, O, Ol : LongInt) : LongInt; stdcall;
  external 'wininet.dll' name 'HttpSendRequestA';
Function HttpQueryInfoA(H, I, B, L, X : LongInt) : LongInt; stdcall;
  external 'wininet.dll' name 'HttpQueryInfoA';
Function InternetReadFile(H, B, N, R : LongInt) : LongInt; stdcall;
  external 'wininet.dll' name 'InternetReadFile';
Function InternetCloseHandle(H : LongInt) : LongInt; stdcall;
  external 'wininet.dll' name 'InternetCloseHandle';



{ ==================================================================== }
{ Utilitaires                                                           }
{ ==================================================================== }

Function RdB(A : LongInt) : LongInt;
Var Q : PByteP;
Begin
  Q := Pointer(A);
  RdB := Q^ And $FF;
End;

Procedure WrB(A, V : LongInt);
Var Q : PByteP;
Begin
  Q := Pointer(A);
  Q^ := V And $FF;
End;

Function RdL(A : LongInt) : LongInt;
Var Q : PLong;
Begin
  Q := Pointer(A);
  RdL := Q^;
End;

Procedure WrL(A, V : LongInt);
Var Q : PLong;
Begin
  Q := Pointer(A);
  Q^ := V;
End;

Procedure MemCopy(Src, Dst, N : LongInt);
Var I : LongInt;
Begin
  If (N <= 0) Or (Src = 0) Or (Dst = 0) Then Exit;
  If Dst <= Src Then
  Begin
    I := 0;
    While I + 4 <= N Do
    Begin
      WrL(Dst + I, RdL(Src + I));
      I := I + 4;
    End;
    While I < N Do
    Begin
      WrB(Dst + I, RdB(Src + I));
      Inc(I);
    End;
  End
  Else
    For I := N - 1 DownTo 0 Do WrB(Dst + I, RdB(Src + I));
End;

Procedure MemFill(Dst, N, V : LongInt);
Var I, W : LongInt;
Begin
  If (N <= 0) Or (Dst = 0) Then Exit;
  V := V And $FF;
  W := V Or (V Shl 8) Or (V Shl 16) Or (V Shl 24);
  I := 0;
  While I + 4 <= N Do
  Begin
    WrL(Dst + I, W);
    I := I + 4;
  End;
  While I < N Do
  Begin
    WrB(Dst + I, V);
    Inc(I);
  End;
End;

Procedure PutZ(A : LongInt; S : String);
Var K : LongInt;
Begin
  For K := 1 To Length(S) Do WrB(A + K - 1, Ord(S[K]));
  WrB(A + Length(S), 0);
End;

Function GetZ(A : LongInt) : String;
Var S : String; K : LongInt;
Begin
  S := '';
  K := 0;
  If A <> 0 Then
    While (K < 255) And (RdB(A + K) <> 0) Do
    Begin
      S := S + Chr(RdB(A + K));
      Inc(K);
    End;
  GetZ := S;
End;

Function Z(S : String) : LongInt;
Begin
  PutZ(LongInt(@NameZ), S);
  Z := LongInt(@NameZ);
End;

Function Z2(S : String) : LongInt;
Begin
  PutZ(LongInt(@NameZ2), S);
  Z2 := LongInt(@NameZ2);
End;

Function IStr(V : LongInt) : String;
Var S : String;
Begin
  Str(V, S);
  IStr := S;
End;

Function SVal(S : String; Def : LongInt) : LongInt;
Var V, C, K : LongInt;
Begin
  K := 1;
  While (K <= Length(S)) And (S[K] = ' ') Do Inc(K);
  V := 0; C := 0;
  If (K <= Length(S)) And (S[K] = '-') Then Inc(K);
  If (K > Length(S)) Or Not (S[K] In ['0'..'9']) Then
  Begin
    SVal := Def;
    Exit;
  End;
  While (K <= Length(S)) And (S[K] In ['0'..'9']) And (C < 9) Do
  Begin
    V := V * 10 + Ord(S[K]) - 48;
    Inc(K); Inc(C);
  End;
  If (Length(S) > 0) And (Pos('-', S) > 0) And (Pos('-', S) < K) Then V := -V;
  SVal := V;
End;

Function Lo16(V : LongInt) : LongInt;
Begin
  Lo16 := V And $FFFF;
End;

Function Hi16(V : LongInt) : LongInt;
Begin
  Hi16 := (V Shr 16) And $FFFF;
End;

Function S16(V : LongInt) : LongInt;
Begin
  V := V And $FFFF;
  If V >= $8000 Then V := V - $10000;
  S16 := V;
End;

Function MinI(A, B : LongInt) : LongInt;
Begin
  If A < B Then MinI := A Else MinI := B;
End;

Function MaxI(A, B : LongInt) : LongInt;
Begin
  If A > B Then MaxI := A Else MaxI := B;
End;

Function LowStr(S : String) : String;
Var K : LongInt;
Begin
  For K := 1 To Length(S) Do
    If (S[K] >= 'A') And (S[K] <= 'Z') Then S[K] := Chr(Ord(S[K]) + 32);
  LowStr := S;
End;

Function UpStr(S : String) : String;
Var K : LongInt;
Begin
  For K := 1 To Length(S) Do
    If (S[K] >= 'a') And (S[K] <= 'z') Then S[K] := Chr(Ord(S[K]) - 32);
  UpStr := S;
End;

Function TrimS(S : String) : String;
Begin
  While (Length(S) > 0) And (S[1] <= ' ') Do Delete(S, 1, 1);
  While (Length(S) > 0) And (S[Length(S)] <= ' ') Do Delete(S, Length(S), 1);
  TrimS := S;
End;

Function StartsWith(S, P : String) : Boolean;
Begin
  StartsWith := LowStr(Copy(S, 1, Length(P))) = LowStr(P);
End;

Function GetEnvS(N : String) : String;
Var B : Array[0..299] Of Byte; K : LongInt;
Begin
  PutZ(LongInt(@NameZ3), N);
  K := GetEnvironmentVariableA(LongInt(@NameZ3), LongInt(@B), 290);
  If (K > 0) And (K < 290) Then GetEnvS := GetZ(LongInt(@B))
  Else GetEnvS := '';
End;

{ trace de diagnostic (SET BROWSER_TRACE=1) : OutputDebugStringA }
Var TraceOn : LongInt;
Procedure Trace(S : String);
Var B : Array[0..259] Of Byte;
Begin
  If TraceOn = 0 Then
  Begin
    If GetEnvS('BROWSER_TRACE') = '1' Then TraceOn := 1 Else TraceOn := 2;
  End;
  If TraceOn <> 1 Then Exit;
  PutZ(LongInt(@B), 'BROWSER: ' + Copy(S, 1, 200) + #13#10);
  OutputDebugStringA(LongInt(@B));
End;

{ reglages (signets, accueil, proxy) : BROWSER.INI du dossier Windows }
Function PrfStr(App, Key : String) : String;
Var B, A, K, D, F : Array[0..299] Of Byte;
Begin
  B[0] := 0; D[0] := 0;
  PutZ(LongInt(@A), App); PutZ(LongInt(@K), Key);
  PutZ(LongInt(@F), 'BROWSER.INI');
  Dummy := GetPrivateProfileStringA(LongInt(@A), LongInt(@K), LongInt(@D),
                                    LongInt(@B), 290, LongInt(@F));
  PrfStr := GetZ(LongInt(@B));
End;

Procedure PrfPut(App, Key, Value : String);
Var B, A, K, F : Array[0..299] Of Byte;
Begin
  PutZ(LongInt(@A), App); PutZ(LongInt(@K), Key); PutZ(LongInt(@B), Value);
  PutZ(LongInt(@F), 'BROWSER.INI');
  If Value = '' Then
    Dummy := WritePrivateProfileStringA(LongInt(@A), LongInt(@K), 0,
                                        LongInt(@F))
  Else
    Dummy := WritePrivateProfileStringA(LongInt(@A), LongInt(@K),
                                        LongInt(@B), LongInt(@F));
End;

{ pile du fil principal : 8 Mo (directive M), sans page de garde. Les fonctions
  recursives (analyse et execution du JavaScript, mise en page, styles)
  s'arretent avant qu'il ne reste moins de 512 Ko : une page tres
  imbriquee (code JavaScript minifie de Google...) donne une erreur de
  script ou une page tronquee, jamais un debordement de pile. }
Const
  STACK_SIZE = 8388608;
  STACK_MARGIN = 524288;
Var
  StackLim : LongInt;

Procedure StackInit;
Var P : LongInt;
Begin
  StackLim := LongInt(@P) - (STACK_SIZE - STACK_MARGIN);
End;

Function StackLow : Boolean;
Var P : LongInt;
Begin
  StackLow := LongInt(@P) < StackLim;
End;

{ memoire privee du processus (DosAllocMem d'OS/2) : 0 si refusee }
Function MemAlloc(N : LongInt) : LongInt;
Begin
  MemAlloc := VirtualAlloc(0, N, MEM_COMMIT Or MEM_RESERVE, PAGE_READWRITE);
End;


Function HexCh(V : LongInt) : Char;
Begin
  If V < 10 Then HexCh := Chr(48 + V) Else HexCh := Chr(55 + V);
End;

Function HexStr8(V : LongInt) : String;
Var S : String; K : LongInt;
Begin
  S := '';
  For K := 7 DownTo 0 Do S := S + HexCh((V Shr (K * 4)) And 15);
  HexStr8 := S;
End;

Function HexDigit(C : Char) : LongInt;
Begin
  If (C >= '0') And (C <= '9') Then HexDigit := Ord(C) - 48
  Else If (C >= 'a') And (C <= 'f') Then HexDigit := Ord(C) - 87
  Else If (C >= 'A') And (C <= 'F') Then HexDigit := Ord(C) - 55
  Else HexDigit := -1;
End;

{ ==================================================================== }
{ Arene de la page : memoire privee du processus, videe a chaque page   }
{ ==================================================================== }

Var
  ArBase, ArUsed, ArSize : LongInt;
  ArFull : Boolean;

Procedure ArenaInit;
Begin
  ArBase := 0; ArSize := ARENA_SIZE;
  While (ArBase = 0) And (ArSize >= 1048576) Do
  Begin
    ArBase := MemAlloc(ArSize);
    If ArBase = 0 Then ArSize := ArSize Div 2;
  End;
  ArUsed := 0; ArFull := False;
End;

Procedure ArenaReset;
Begin
  ArUsed := 0; ArFull := False;
End;

{ bloc de N octets mis a zero ; 0 si l'arene est pleine }
Function ArAlloc(N : LongInt) : LongInt;
Begin
  ArAlloc := 0;
  If (ArBase = 0) Or (N < 0) Then Exit;
  N := (N + 3) And Not 3;
  If ArUsed + N > ArSize Then
  Begin
    ArFull := True;
    Exit;
  End;
  ArAlloc := ArBase + ArUsed;
  MemFill(ArBase + ArUsed, N, 0);
  ArUsed := ArUsed + N;
End;

{ copie d'une chaine dans l'arene }
Function ArStr(S : String) : LongInt;
Var A, K : LongInt;
Begin
  A := ArAlloc(Length(S) + 1);
  If A <> 0 Then
    For K := 1 To Length(S) Do WrB(A + K - 1, Ord(S[K]));
  ArStr := A;
End;

{ chaine courte dans l'arene, precedee de sa longueur (relue par
  ArGet(A + 1, RdB(A))) ; 0 si l'arene est pleine }
Function ArPStr(S : String) : LongInt;
Var A, K : LongInt;
Begin
  A := ArAlloc(Length(S) + 1);
  If A <> 0 Then
  Begin
    WrB(A, Length(S));
    For K := 1 To Length(S) Do WrB(A + K, Ord(S[K]));
  End;
  ArPStr := A;
End;

{ chaine (255 au plus) lue dans l'arene }
Function ArGet(A, N : LongInt) : String;
Var S : String; K : LongInt;
Begin
  S := '';
  If (A <> 0) And (N > 0) Then
  Begin
    If N > 254 Then N := 254;      { + NUL de OS2PC : 256 octets }
    S[0] := Chr(N);
    For K := 1 To N Do S[K] := Chr(RdB(A + K - 1));
  End;
  ArGet := S;
End;

{ ==================================================================== }
{ Jeux de caracteres : la police de PM est celle du VGA (page de codes  }
{ 437) ; UTF-8, ISO-8859-1 et windows-1252 y sont convertis             }
{ ==================================================================== }

Const
  { U+00A0..U+00FF -> page de codes 437 (lettre sans accent si absente) }
  Lat2Cp : Array[0..95] Of Byte = (
    255, 173, 155, 156, 63, 157, 124, 21, 34, 99, 166, 174, 170, 0, 82, 45,
    248, 241, 253, 51, 39, 230, 20, 250, 44, 49, 167, 175, 172, 171, 63, 168,
    65, 65, 65, 65, 142, 143, 146, 128, 69, 144, 69, 69, 73, 73, 73, 73,
    68, 165, 79, 79, 79, 79, 153, 120, 79, 85, 85, 85, 154, 89, 63, 225,
    133, 160, 131, 97, 132, 134, 145, 135, 138, 130, 136, 137, 141, 161, 140, 139,
    100, 164, 149, 162, 147, 111, 148, 246, 111, 151, 163, 150, 129, 121, 63, 152);
  { page de codes 437 (128..255) -> Unicode (envoi des formulaires) }
  Cp2Uni : Array[0..127] Of LongInt = (
    $00C7, $00FC, $00E9, $00E2, $00E4, $00E0, $00E5, $00E7, $00EA, $00EB, $00E8, $00EF, $00EE, $00EC, $00C4, $00C5,
    $00C9, $00E6, $00C6, $00F4, $00F6, $00F2, $00FB, $00F9, $00FF, $00D6, $00DC, $00A2, $00A3, $00A5, $20A7, $0192,
    $00E1, $00ED, $00F3, $00FA, $00F1, $00D1, $00AA, $00BA, $00BF, $2310, $00AC, $00BD, $00BC, $00A1, $00AB, $00BB,
    $2591, $2592, $2593, $2502, $2524, $2561, $2562, $2556, $2555, $2563, $2551, $2557, $255D, $255C, $255B, $2510,
    $2514, $2534, $252C, $251C, $2500, $253C, $255E, $255F, $255A, $2554, $2569, $2566, $2560, $2550, $256C, $2567,
    $2568, $2564, $2565, $2559, $2558, $2552, $2553, $256B, $256A, $2518, $250C, $2588, $2584, $258C, $2590, $2580,
    $03B1, $00DF, $0393, $03C0, $03A3, $03C3, $00B5, $03C4, $03A6, $0398, $03A9, $03B4, $221E, $03C6, $03B5, $2229,
    $2261, $00B1, $2265, $2264, $2320, $2321, $00F7, $2248, $00B0, $2219, $00B7, $221A, $207F, $00B2, $25A0, $00A0);
  { windows-1252, 80h..9Fh -> Unicode }
  W1252 : Array[0..31] Of LongInt = (
    $20AC, 0, $201A, $0192, $201E, $2026, $2020, $2021, $02C6, $2030, $0160, $2039, $0152, 0, $017D, 0,
    0, $2018, $2019, $201C, $201D, $2022, $2013, $2014, $02DC, $2122, $0161, $203A, $0153, 0, $017E, $0178);

{ point de code Unicode -> caractere de la page 437 ; 0 : a omettre }
Function UniToCp(U : LongInt) : LongInt;
Begin
  If U < 0 Then UniToCp := 63
  Else If U < 128 Then UniToCp := U
  Else If U < 160 Then UniToCp := 32
  Else If U < 256 Then UniToCp := Lat2Cp[U - 160]
  Else
    Case U Of
      $2018, $2019, $201A, $2032, $02BC : UniToCp := 39;
      $201C, $201D, $201E, $2033 : UniToCp := 34;
      $2013, $2014, $2010, $2011, $2012, $2015, $2212 : UniToCp := 45;
      $2022, $2219, $25CF, $25E6 : UniToCp := 7;
      $2026 : UniToCp := 46;
      $20AC : UniToCp := 69;
      $2122 : UniToCp := 84;
      $2039 : UniToCp := 60;
      $203A : UniToCp := 62;
      $0152 : UniToCp := 79;
      $0153 : UniToCp := 111;
      $0160 : UniToCp := 83;
      $0161 : UniToCp := 115;
      $0178 : UniToCp := 89;
      $2002, $2003, $2009, $200A, $202F, $205F, $3000 : UniToCp := 32;
      $200B, $200C, $200D, $200E, $200F, $FEFF, $00AD : UniToCp := 0;
      $00B7 : UniToCp := 250;
      $2190 : UniToCp := 27;
      $2192 : UniToCp := 26;
      $2191 : UniToCp := 24;
      $2193 : UniToCp := 25;
      $25B2 : UniToCp := 30;
      $25BC : UniToCp := 31;
      $25BA, $25B6 : UniToCp := 16;
      $25C4, $25C0 : UniToCp := 17;
      $2264 : UniToCp := 243;
      $2265 : UniToCp := 242;
      $00D7, $2715, $2716 : UniToCp := 120;
      $2713, $2714 : UniToCp := 251;
    Else
      UniToCp := 63;
    End;
End;

{ caractere de la page 437 -> point de code Unicode }
Function CpToUni(C : LongInt) : LongInt;
Begin
  C := C And 255;
  If C < 128 Then CpToUni := C Else CpToUni := Cp2Uni[C - 128];
End;

{ ==================================================================== }
{ Adresses (URL)                                                        }
{ ==================================================================== }

Var
  UScheme, UHost, UPath : String;
  UPort : LongInt;

{ decoupe "schema://hote:port/chemin" ; faux si l'adresse n'est pas
  reconnue }
Function SplitUrl(U : String) : Boolean;
Var K : LongInt; H : String;
Begin
  SplitUrl := False;
  UScheme := ''; UHost := ''; UPath := '/'; UPort := 80;
  K := Pos('://', U);
  If K = 0 Then Exit;
  UScheme := LowStr(Copy(U, 1, K - 1));
  Delete(U, 1, K + 2);
  If UScheme = 'https' Then UPort := 443
  Else If UScheme = 'ftp' Then UPort := 21;
  K := 1;
  While (K <= Length(U)) And (U[K] <> '/') And (U[K] <> '?') And (U[K] <> '#') Do Inc(K);
  H := Copy(U, 1, K - 1);
  UPath := Copy(U, K, 255);
  If (UPath = '') Or (UPath[1] <> '/') Then UPath := '/' + UPath;
  K := Pos('#', UPath);
  If K > 0 Then UPath := Copy(UPath, 1, K - 1);
  { utilisateur:motdepasse@ ignores }
  K := Pos('@', H);
  If K > 0 Then Delete(H, 1, K);
  K := Pos(':', H);
  If K > 0 Then
  Begin
    UPort := SVal(Copy(H, K + 1, 6), UPort);
    H := Copy(H, 1, K - 1);
  End;
  UHost := LowStr(H);
  SplitUrl := UHost <> '';
End;

{ adresse tapee par l'utilisateur -> adresse complete }
Function NormalizeUrl(U : String) : String;
Begin
  U := TrimS(U);
  If U = '' Then
  Begin
    NormalizeUrl := '';
    Exit;
  End;
  { view-source:adresse : code source de la page (adresse normalisee) }
  If StartsWith(LowStr(U), 'view-source:') Then
  Begin
    U := Copy(U, 13, 255);
    If U = '' Then NormalizeUrl := '' Else NormalizeUrl := 'view-source:' + NormalizeUrl(U);
    Exit;
  End;
  If (Length(U) >= 2) And (U[2] = ':') And (UpCase(U[1]) In ['A'..'Z']) Then
    U := 'file:///' + U
  Else If StartsWith(U, 'about:') Or StartsWith(U, 'file:') Or (Pos('://', U) > 0) Then
  Else If StartsWith(U, 'www.') Or (Pos('.', U) > 0) Then U := 'http://' + U
  Else U := 'http://www.' + U + '.com/';
  If (Pos('://', U) > 0) And (Pos('/', Copy(U, Pos('://', U) + 3, 255)) = 0) And Not StartsWith(U, 'file:') Then
    U := U + '/';
  NormalizeUrl := U;
End;

{ adresse relative R par rapport a la base B (RFC 3986, simplifie) }
Function ResolveUrl(B, R : String) : String;
Var K : LongInt; Dir, Q, Root : String;
Begin
  R := TrimS(R);
  { entites deja decodees ; espaces encodes }
  While Pos(' ', R) > 0 Do
  Begin
    K := Pos(' ', R);
    Delete(R, K, 1);
    Insert('%20', R, K);
  End;
  If R = '' Then
  Begin
    ResolveUrl := B;
    Exit;
  End;
  If (Pos('://', R) > 0) And (Pos('://', R) < 12) Then
  Begin
    ResolveUrl := R;
    Exit;
  End;
  If StartsWith(R, 'about:') Or StartsWith(R, 'mailto:') Or StartsWith(R, 'javascript:') Or
     StartsWith(R, 'data:') Or StartsWith(R, 'file:') Then
  Begin
    ResolveUrl := R;
    Exit;
  End;
  K := Pos('://', B);
  If K = 0 Then
  Begin
    ResolveUrl := R;
    Exit;
  End;
  { racine : schema://hote:port }
  Root := B;
  K := K + 3;
  While (K <= Length(Root)) And (Root[K] <> '/') And (Root[K] <> '?') And (Root[K] <> '#') Do Inc(K);
  Q := Copy(B, K, 255);
  Root := Copy(B, 1, K - 1);
  If StartsWith(B, 'file:') Then Root := 'file://';
  If Copy(R, 1, 2) = '//' Then
  Begin
    ResolveUrl := Copy(B, 1, Pos('://', B)) + R;
    Exit;
  End;
  If R[1] = '/' Then
  Begin
    ResolveUrl := Root + R;
    Exit;
  End;
  { chemin de la base sans requete ni fragment }
  K := Pos('#', Q);
  If K > 0 Then Q := Copy(Q, 1, K - 1);
  If R[1] = '#' Then
  Begin
    ResolveUrl := Root + Q + R;
    Exit;
  End;
  K := Pos('?', Q);
  If K > 0 Then Q := Copy(Q, 1, K - 1);
  If R[1] = '?' Then
  Begin
    ResolveUrl := Root + Q + R;
    Exit;
  End;
  If Q = '' Then Q := '/';
  Dir := Q;
  While (Length(Dir) > 0) And (Dir[Length(Dir)] <> '/') Do Delete(Dir, Length(Dir), 1);
  If Dir = '' Then Dir := '/';
  { ./ et ../ }
  Repeat
    If Copy(R, 1, 2) = './' Then Delete(R, 1, 2)
    Else If Copy(R, 1, 3) = '../' Then
    Begin
      Delete(R, 1, 3);
      If Length(Dir) > 1 Then
      Begin
        Delete(Dir, Length(Dir), 1);
        While (Length(Dir) > 0) And (Dir[Length(Dir)] <> '/') Do Delete(Dir, Length(Dir), 1);
        If Dir = '' Then Dir := '/';
      End;
    End
    Else If R = '..' Then
    Begin
      R := '';
      If Length(Dir) > 1 Then
      Begin
        Delete(Dir, Length(Dir), 1);
        While (Length(Dir) > 0) And (Dir[Length(Dir)] <> '/') Do Delete(Dir, Length(Dir), 1);
      End;
    End
    Else Break;
  Until False;
  ResolveUrl := Root + Dir + R;
End;

{ encodage d'une valeur de formulaire (application/x-www-form-urlencoded,
  UTF-8) }
Function FormEncode(S : String) : String;
Var K, U : LongInt; R : String; C : Char;
Const Hx : String[16] = '0123456789ABCDEF';
Begin
  R := '';
  For K := 1 To Length(S) Do
  Begin
    C := S[K];
    If Length(R) > 240 Then Break;
    If C In ['A'..'Z', 'a'..'z', '0'..'9', '-', '_', '.', '*'] Then R := R + C
    Else If C = ' ' Then R := R + '+'
    Else
    Begin
      U := CpToUni(Ord(C));
      If U < $80 Then R := R + '%' + Hx[(U Shr 4) + 1] + Hx[(U And 15) + 1]
      Else If U < $800 Then
        R := R + '%' + Hx[((($C0 Or (U Shr 6)) Shr 4) And 15) + 1] + Hx[(($C0 Or (U Shr 6)) And 15) + 1] +
             '%' + Hx[((($80 Or (U And 63)) Shr 4) And 15) + 1] + Hx[(($80 Or (U And 63)) And 15) + 1]
      Else
        R := R + '%' + Hx[((($E0 Or (U Shr 12)) Shr 4) And 15) + 1] + Hx[(($E0 Or (U Shr 12)) And 15) + 1] +
             '%' + Hx[((($80 Or ((U Shr 6) And 63)) Shr 4) And 15) + 1] + Hx[(($80 Or ((U Shr 6) And 63)) And 15) + 1] +
             '%' + Hx[((($80 Or (U And 63)) Shr 4) And 15) + 1] + Hx[(($80 Or (U And 63)) And 15) + 1];
    End;
  End;
  FormEncode := R;
End;

{ %XX d'un chemin de fichier local }
Function UrlDecode(S : String) : String;
Var K : LongInt; R : String;
Begin
  R := '';
  K := 1;
  While K <= Length(S) Do
  Begin
    If (S[K] = '%') And (K + 2 <= Length(S)) And (HexDigit(S[K + 1]) >= 0) And (HexDigit(S[K + 2]) >= 0) Then
    Begin
      R := R + Chr(HexDigit(S[K + 1]) * 16 + HexDigit(S[K + 2]));
      K := K + 3;
    End
    Else
    Begin
      R := R + S[K];
      Inc(K);
    End;
  End;
  UrlDecode := R;
End;

{ ==================================================================== }
{ Chargement (HTTP par TCPIP32.DLL, fichiers locaux, pages internes),   }
{ dans un fil d'execution a part                                        }
{ ==================================================================== }

Var
  { tampon du document (source HTML) et tampon d'une image }
  SrcBuf, SrcLen, ImgBuf, ImgLen : LongInt;
  { requete en cours (fil de chargement) }
  FUrl, FPost, FCType, FLocation, FErr, FFinalUrl : String;
  FStatus, FBytes, FTotal, FTarget, FBuf, FCap : LongInt;
  FBusy, FDone, FAbort : LongInt;
  FHdr : Array[0..8191] Of Byte;
  FNet : Array[0..16383] Of Byte;
  ProxyHost : String;
  ProxyPort : LongInt;
  NetReady : LongInt;
  ThreadTid : LongInt;

Procedure ProxyLoad;
Var S : String; K : LongInt;
Begin
  S := PrfStr('BROWSER', 'PROXY');
  If S = '' Then S := GetEnvS('HTTP_PROXY');
  If StartsWith(S, 'http://') Then Delete(S, 1, 7);
  While (Length(S) > 0) And (S[Length(S)] = '/') Do Delete(S, Length(S), 1);
  ProxyHost := ''; ProxyPort := 0;
  K := Pos(':', S);
  If K > 1 Then
  Begin
    ProxyHost := Copy(S, 1, K - 1);
    ProxyPort := SVal(Copy(S, K + 1, 6), 0);
    If ProxyPort <= 0 Then ProxyHost := '';
  End;
End;

{ ajoute des octets au tampon de destination (borne : FCap) }
Procedure FPut(P, N : LongInt);
Begin
  If N <= 0 Then Exit;
  If FTotal + N > FCap Then N := FCap - FTotal;
  If N > 0 Then
  Begin
    MemCopy(P, FBuf + FTotal, N);
    FTotal := FTotal + N;
  End;
End;

Procedure FPutS(S : String);
Var K : LongInt;
Begin
  For K := 1 To Length(S) Do
    If FTotal < FCap Then
    Begin
      WrB(FBuf + FTotal, Ord(S[K]));
      Inc(FTotal);
    End;
End;

Var
  InetH : LongInt;                { session WININET (InternetOpenA) }
  InetPx : String;                { proxy de la session ouverte }

{ valeur d'un en-tete de la reponse (HttpQueryInfoA) ; '' si absent }
Function HttpHeader(R, Info : LongInt) : String;
Var B : Array[0..299] Of Byte; L : LongInt;
Begin
  L := 290; B[0] := 0;
  If HttpQueryInfoA(R, Info, LongInt(@B), LongInt(@L), 0) = 0 Then
    HttpHeader := ''
  Else
  Begin
    If (L < 0) Or (L > 290) Then L := 290;
    B[L] := 0;
    HttpHeader := GetZ(LongInt(@B));
  End;
End;

{ une requete HTTP ou HTTPS par WININET ; FStatus : code HTTP, ou -1
  (erreur, FErr). Les redirections sont suivies par FetchUrl
  (INTERNET_FLAG_NO_AUTO_REDIRECT), comme dans la version d'OS/2. }
Procedure HttpOnce(Url : String);
Var C, R, N, K, Fl, Port, Cap : LongInt;
    Host, PathQ, Hdr, Px, Verb, Scheme : String;
    Ab, Pb, Hb, Ob, Vb, Xb : Array[0..299] Of Byte;
Begin
  FStatus := -1; FCType := ''; FLocation := ''; FTotal := 0;
  If Not SplitUrl(Url) Then
  Begin
    FErr := 'Adresse non valable : ' + Url;
    Exit;
  End;
  Scheme := UScheme; Host := UHost; Port := UPort; PathQ := UPath;
  If (Scheme <> 'http') And (Scheme <> 'https') Then
  Begin
    FErr := 'Protocole non pris en charge : ' + Scheme + '://';
    Exit;
  End;
  { session : rouverte quand le proxy change }
  Px := '';
  If ProxyHost <> '' Then Px := ProxyHost + ':' + IStr(ProxyPort);
  If (InetH = 0) Or (Px <> InetPx) Then
  Begin
    If InetH <> 0 Then Dummy := InternetCloseHandle(InetH);
    PutZ(LongInt(@Ab), HTTP_UA); PutZ(LongInt(@Pb), Px);
    If Px <> '' Then
      InetH := InternetOpenA(LongInt(@Ab), INTERNET_OPEN_TYPE_PROXY,
                             LongInt(@Pb), 0, 0)
    Else
      InetH := InternetOpenA(LongInt(@Ab), INTERNET_OPEN_TYPE_PRECONFIG, 0,
                             0, 0);
    InetPx := Px;
  End;
  If InetH = 0 Then
  Begin
    FErr := 'Le reseau n''est pas disponible (WININET).';
    Exit;
  End;
  PutZ(LongInt(@Hb), Host);
  C := InternetConnectA(InetH, LongInt(@Hb), Port, 0, 0,
                        INTERNET_SERVICE_HTTP, 0, 0);
  If C = 0 Then
  Begin
    FErr := 'Connexion impossible a ' + Host + '.';
    Exit;
  End;
  If FPost <> '' Then Verb := 'POST' Else Verb := 'GET';
  PutZ(LongInt(@Vb), Verb);
  PutZ(LongInt(@Ob), PathQ);
  Fl := INTERNET_FLAG_RELOAD Or INTERNET_FLAG_NO_CACHE_WRITE Or
        INTERNET_FLAG_NO_AUTO_REDIRECT;
  If Scheme = 'https' Then Fl := Fl Or INTERNET_FLAG_SECURE;
  R := HttpOpenRequestA(C, LongInt(@Vb), LongInt(@Ob), 0, 0, 0, Fl, 0);
  If R = 0 Then
  Begin
    FErr := 'Requete impossible vers ' + Host + '.';
    Dummy := InternetCloseHandle(C);
    Exit;
  End;
  Hdr := 'Accept-Language: fr-CA, fr, en' + #13#10 +
         'Accept-Charset: utf-8, iso-8859-1' + #13#10;
  If FPost <> '' Then
    Hdr := Hdr + 'Content-Type: application/x-www-form-urlencoded' + #13#10;
  PutZ(LongInt(@Xb), Hdr);
  { corps du POST : dans FNet (le fil de chargement en est seul maitre) }
  For K := 1 To Length(FPost) Do FNet[K - 1] := Ord(FPost[K]);
  If HttpSendRequestA(R, LongInt(@Xb), Length(Hdr), LongInt(@FNet),
                      Length(FPost)) = 0 Then
  Begin
    If Scheme = 'https' Then
      FErr := 'Connexion securisee impossible a ' + Host + ':' + IStr(Port) +
              ' (serveur injoignable, nom inconnu ou echec de la ' +
              'negociation TLS 1.2).'
    Else
      FErr := 'Connexion impossible a ' + Host + ':' + IStr(Port) +
              ' (serveur injoignable ou nom inconnu ; erreur ' +
              IStr(GetLastError) + ').';
    Dummy := InternetCloseHandle(R);
    Dummy := InternetCloseHandle(C);
    Exit;
  End;
  FStatus := SVal(HttpHeader(R, HTTP_QUERY_STATUS_CODE), -1);
  FCType := LowStr(HttpHeader(R, HTTP_QUERY_CONTENT_TYPE));
  FLocation := HttpHeader(R, HTTP_QUERY_LOCATION);
  { corps de la reponse (Content-Length, blocs : decodes par WININET) }
  Repeat
    If FAbort <> 0 Then
    Begin
      FErr := 'Chargement interrompu.';
      Break;
    End;
    N := 0;
    Cap := SizeOf(FNet);
    If InternetReadFile(R, LongInt(@FNet), Cap, LongInt(@N)) = 0 Then N := 0;
    If N <= 0 Then Break;
    FBytes := FBytes + N;
    FPut(LongInt(@FNet), N);
  Until FTotal >= FCap;
  Dummy := InternetCloseHandle(R);
  Dummy := InternetCloseHandle(C);
  If (FStatus = -1) And (FErr = '') Then
    FErr := 'Reponse du serveur ' + Host + ' non valable.';
End;

{ fichier local (file:///C:/... ou C:\...) }
Procedure FileOnce(Url : String);
Var P : String; H, N, K : LongInt; B : Array[0..299] Of Byte;
Begin
  FStatus := -1; FTotal := 0; FCType := '';
  P := Url;
  If StartsWith(P, 'file:') Then
  Begin
    Delete(P, 1, 5);
    While (Length(P) > 0) And (P[1] = '/') Do Delete(P, 1, 1);
  End;
  P := UrlDecode(P);
  K := Pos('?', P);
  If K > 0 Then P := Copy(P, 1, K - 1);
  K := Pos('#', P);
  If K > 0 Then P := Copy(P, 1, K - 1);
  For K := 1 To Length(P) Do
    If P[K] = '/' Then P[K] := '\';
  If (Length(P) >= 2) And (P[2] = '|') Then P[2] := ':';
  PutZ(LongInt(@B), P);
  H := CreateFileA(LongInt(@B), GENERIC_READ, 1, 0, OPEN_EXISTING, 0, 0);
  If (H = INVALID_HANDLE) Or (H = 0) Then
  Begin
    FErr := 'Fichier introuvable : ' + P;
    Exit;
  End;
  Repeat
    N := 0;
    If ReadFile(H, LongInt(@FNet), SizeOf(FNet), LongInt(@N), 0) = 0 Then
      N := 0;
    FPut(LongInt(@FNet), N);
    FBytes := FBytes + N;
  Until (N <= 0) Or (FTotal >= FCap) Or (FAbort <> 0);
  Dummy := CloseHandle(H);
  FStatus := 200;
  P := LowStr(P);
  If (Pos('.htm', P) > 0) Or (Pos('.html', P) > 0) Then FCType := 'text/html'
  Else If Pos('.gif', P) > 0 Then FCType := 'image/gif'
  Else If Pos('.png', P) > 0 Then FCType := 'image/png'
  Else If (Pos('.jpg', P) > 0) Or (Pos('.jpeg', P) > 0) Then
    FCType := 'image/jpeg'
  Else If Pos('.bmp', P) > 0 Then FCType := 'image/bmp'
  Else If Pos('.css', P) > 0 Then FCType := 'text/css'
  Else If Pos('.js', P) > 0 Then FCType := 'application/javascript'
  Else FCType := 'text/plain';
End;

{ page interne : accueil du navigateur }
Procedure AboutHome;
Begin
  FTotal := 0; FStatus := 200; FCType := 'text/html; charset=ibm437';
  FPutS('<html><head><title>Bienvenue dans le Navigateur Web de ' +
        'Pasdows 95</title></head>');
  FPutS('<body bgcolor="#FFFFFF" text="#000000" link="#0000A8" ' +
        'vlink="#800080">');
  FPutS('<table width="100%" cellpadding="8" bgcolor="#008080"><tr><td>');
  FPutS('<font color="#FFFFFF" size="6"><b>Navigateur Web de Pasdows 95' +
        '</b></font><br>');
  FPutS('<font color="#E0FFFF">Le Web sur votre bureau Windows 95, en ' +
        'HTTP et en HTTPS.</font>');
  FPutS('</td></tr></table>');
  FPutS('<h2>Pour commencer</h2><p>Tapez une adresse dans le champ ' +
        '<b>Adresse</b>, puis Entr' + Chr(130) +
        'e ou <b>Aller</b>. Quelques sites :</p><ul>');
  FPutS('<li><a href="https://www.google.ca/">Google Canada</a> - ' +
        'recherche sur le Web</li>');
  FPutS('<li><a href="https://www.gladir.com/">Gladir.com</a> - le site ' +
        'du projet Pasdows 95</li>');
  FPutS('<li><a href="http://www.gladir.com/pasdows95/">Pasdows 95</a> - ' +
        'documentation du clone de Windows 95</li>');
  FPutS('<li><a href="file:///C:/">C:\</a> - fichiers HTML de votre ' +
        'disque (file:///)</li></ul>');
  FPutS('<h2>Ce que sait faire ce navigateur</h2><table border="1" ' +
        'cellpadding="4">');
  FPutS('<tr><th>Fonction</th><th>Description</th></tr>');
  FPutS('<tr><td>HTML</td><td>Titres, paragraphes, listes, tableaux, ' +
        'formulaires, liens, polices et couleurs</td></tr>');
  FPutS('<tr><td>Images</td><td>GIF, PNG, JPEG et BMP</td></tr>');
  FPutS('<tr><td>Feuilles de style</td><td>Couleurs, fonds, alignement, ' +
        'gras, italique, soulignement, display: none</td></tr>');
  FPutS('<tr><td>JavaScript</td><td>DOM, ' + Chr(130) + 'v' + Chr(130) +
        'nements, minuteurs, console</td></tr>');
  FPutS('<tr><td>Navigation</td><td>Pr' + Chr(130) + 'c' + Chr(130) +
        'dent, Suivant, Actualiser, Arr' + Chr(136) +
        'ter, Accueil, historique, signets</td></tr>');
  FPutS('<tr><td>Outils</td><td>Code source (Ctrl+U), codes QR, outils ' +
        'de d' + Chr(130) + 'veloppement (F12)</td></tr>');
  FPutS('<tr><td>R' + Chr(130) + 'seau</td><td>HTTP/1.1 et HTTPS (TLS ' +
        '1.2) par WININET.DLL, proxy HTTP</td></tr></table>');
  FPutS('<p><small>Pasdows 95 - programme ' + Chr(130) +
        'crit en Pascal et compil' + Chr(130) +
        ' par WPC.</small></p>');
  FPutS('</body></html>');
End;

{ page d'erreur }
Procedure ErrorPage(Url, Msg : String);
Begin
  FTotal := 0; FStatus := 200; FCType := 'text/html; charset=ibm437';
  FPutS('<html><head><title>Page introuvable</title></head>' +
        '<body bgcolor="#FFFFFF">');
  FPutS('<table cellpadding="6"><tr><td bgcolor="#A80000"><font ' +
        'color="#FFFFFF" size="5"><b>!</b></font></td><td>');
  FPutS('<h2>Impossible d''afficher la page</h2></td></tr></table>');
  FPutS('<p><b>Adresse :</b> ' + Url + '</p><p>' + Msg + '</p>');
  FPutS('<p>V' + Chr(130) + 'rifiez l''adresse, la connexion r' +
        Chr(130) + 'seau (Panneau de configuration - R' + Chr(130) +
        'seau) et le proxy (menu Options), ');
  FPutS('puis cliquez <b>Actualiser</b>.</p><p><a href="about:home">Page ' +
        'd''accueil du navigateur</a></p></body></html>');
End;

{ chargement complet d'une adresse : redirections, pages internes ;
  resultat dans FBuf (FTotal octets), FCType, FFinalUrl }
Procedure FetchUrl(Url : String; ErrPage : Boolean);
Var R : LongInt; L : String;
Begin
  FErr := ''; FBytes := 0; FFinalUrl := Url;
  R := 0;
  Repeat
    FFinalUrl := Url;
    If StartsWith(Url, 'about:') Then
    Begin
      If ErrPage Then AboutHome Else FStatus := -1;
      Exit;
    End;
    If StartsWith(Url, 'file:') Then FileOnce(Url)
    Else HttpOnce(Url);
    If (FStatus >= 300) And (FStatus < 400) And (FLocation <> '') And
       (R < MAX_REDIRECT) Then
    Begin
      L := ResolveUrl(Url, FLocation);
      { 303 et ancien usage de 301/302 : la redirection se fait en GET }
      If FStatus <> 307 Then FPost := '';
      Url := L;
      Inc(R);
    End
    Else Break;
  Until FAbort <> 0;
  If FStatus < 0 Then
  Begin
    If ErrPage Then ErrorPage(Url, FErr);
  End
  Else If (FStatus >= 400) And ErrPage And (FTotal < 64) Then
    ErrorPage(Url, 'Le serveur a repondu : erreur ' + IStr(FStatus) + '.');
End;

{ coprocesseur : toutes les exceptions masquees (mot de controle 027Fh,
  celui de Windows, double precision). Le runtime de WPC demasque les
  exceptions d'operation non valide, de division par zero et de
  depassement (1332h, comme FPC) ; or le JavaScript calcule en IEEE 754
  (Infinity, NaN, 1e300 * 1e300) et une page Web ne doit jamais arreter
  le navigateur. }
Procedure FpuQuiet;
Begin
  asm
    push 639;
    fldcw word ptr [esp];
    pop eax;
  end;
End;

{ fil de chargement (CreateThread) : FTarget 0 : document (SrcBuf),
  1 : image ou ressource (ImgBuf) }
Function FetchThread(Arg : LongInt) : LongInt; stdcall;
Begin
  FpuQuiet;
  If FTarget = 0 Then
  Begin
    FBuf := SrcBuf; FCap := SRC_MAX;
    FetchUrl(FUrl, True);
    SrcLen := FTotal;
  End
  Else
  Begin
    FBuf := ImgBuf; FCap := SRC_MAX;
    FetchUrl(FUrl, False);
    If (FStatus < 200) Or (FStatus >= 300) Then FTotal := 0;
    ImgLen := FTotal;
  End;
  FDone := 1;
  FBusy := 0;
  FetchThread := 0;
End;

{ lance un chargement ; faux si un chargement est deja en cours }
Function StartFetch(Url, Post : String; Target : LongInt) : Boolean;
Var H : LongInt;
Begin
  StartFetch := False;
  If FBusy <> 0 Then Exit;
  FUrl := Url; FPost := Post; FTarget := Target;
  FDone := 0; FAbort := 0; FBusy := 1; FBytes := 0; FTotal := 0;
  H := CreateThread(0, 262144, LongInt(@FetchThread), 0, 0,
                    LongInt(@ThreadTid));
  If H = 0 Then
  Begin
    { sans fil : chargement direct }
    Dummy := FetchThread(0);
  End
  Else Dummy := CloseHandle(H);
  StartFetch := True;
End;


{ ==================================================================== }
{ Conversion du document en page de codes 437 (sur place)               }
{ ==================================================================== }

{ jeu de caracteres : en-tete Content-Type, sinon <meta charset> }
Function DocCharset(CType : String) : LongInt;
Var K, I, N : LongInt; S : String;
Begin
  { 0 : UTF-8, 1 : ISO-8859-1 / windows-1252, 2 : deja 437 }
  DocCharset := -1;
  K := Pos('charset=', CType);
  If K > 0 Then
  Begin
    S := Copy(CType, K + 8, 20);
    If (Pos('utf-8', S) > 0) Or (Pos('utf8', S) > 0) Then DocCharset := 0
    Else If Pos('437', S) > 0 Then DocCharset := 2
    Else DocCharset := 1;
    Exit;
  End;
  { <meta charset="..."> ou http-equiv dans les 4 premiers Ko }
  N := MinI(SrcLen, 4096);
  S := '';
  For I := 0 To N - 1 Do
  Begin
    If Length(S) >= 250 Then Delete(S, 1, 100);
    S := S + Chr(RdB(SrcBuf + I) Or $20);
    K := Pos('charset=', S);
    If (K > 0) And (Length(S) > K + 12) Then
    Begin
      S := Copy(S, K + 8, 12);
      If (Pos('utf-8', S) > 0) Or (Pos('utf8', S) > 0) Then DocCharset := 0 Else DocCharset := 1;
      Exit;
    End;
  End;
End;

{ y a-t-il des suites UTF-8 valables ? (document sans jeu declare) }
Function LooksUtf8 : Boolean;
Var I, J, N, B, Good, Bad : LongInt; Ok : Boolean;
Begin
  Good := 0; Bad := 0;
  I := 0;
  While (I < SrcLen) And (I < 200000) Do
  Begin
    B := RdB(SrcBuf + I);
    Inc(I);
    If B >= $80 Then
    Begin
      { longueur de la suite d'apres l'octet de tete }
      If (B >= $C2) And (B <= $DF) Then N := 1
      Else If (B >= $E0) And (B <= $EF) Then N := 2
      Else If (B >= $F0) And (B <= $F4) Then N := 3
      Else N := 0;
      Ok := N > 0;
      J := 0;
      While Ok And (J < N) Do
      Begin
        If (I + J >= SrcLen) Or ((RdB(SrcBuf + I + J) And $C0) <> $80) Then Ok := False;
        Inc(J);
      End;
      If Ok Then
      Begin
        Inc(Good); I := I + N;
      End
      Else Inc(Bad);
    End;
  End;
  LooksUtf8 := Good > Bad;
End;

Procedure ConvertSource(CType : String);
Var Cs, I, O, B, U, N, K : LongInt;
Begin
  Cs := DocCharset(CType);
  If Cs = 2 Then Exit;
  If Cs < 0 Then
  Begin
    If LooksUtf8 Then Cs := 0 Else Cs := 1;
  End;
  I := 0; O := 0;
  { marque d'ordre des octets UTF-8 }
  If (SrcLen >= 3) And (RdB(SrcBuf) = $EF) And (RdB(SrcBuf + 1) = $BB) And (RdB(SrcBuf + 2) = $BF) Then
  Begin
    I := 3; Cs := 0;
  End;
  While I < SrcLen Do
  Begin
    B := RdB(SrcBuf + I);
    Inc(I);
    If B < $80 Then U := B
    Else If Cs = 0 Then
    Begin
      If (B And $E0) = $C0 Then
      Begin
        N := 1; U := B And $1F;
      End
      Else If (B And $F0) = $E0 Then
      Begin
        N := 2; U := B And $0F;
      End
      Else If (B And $F8) = $F0 Then
      Begin
        N := 3; U := B And $07;
      End
      Else
      Begin
        N := 0; U := 63;
      End;
      For K := 1 To N Do
        If (I < SrcLen) And ((RdB(SrcBuf + I) And $C0) = $80) Then
        Begin
          U := (U Shl 6) Or (RdB(SrcBuf + I) And $3F);
          Inc(I);
        End
        Else U := 63;
    End
    Else If (B >= $80) And (B < $A0) Then
    Begin
      U := W1252[B - $80];
      If U = 0 Then U := 63;
    End
    Else U := B;
    U := UniToCp(U);
    If U <> 0 Then
    Begin
      WrB(SrcBuf + O, U);
      Inc(O);
    End;
  End;
  SrcLen := O;
End;

{ ==================================================================== }
{ Analyseur HTML (d'apres ParseHTML du navigateur d'origine)            }
{ ==================================================================== }

Const
  { entites des lettres Latin-1 192..255 }
  EntL1 : Array[0..63] Of String[6] = (
    'Agrave', 'Aacute', 'Acirc', 'Atilde', 'Auml', 'Aring', 'AElig', 'Ccedil',
    'Egrave', 'Eacute', 'Ecirc', 'Euml', 'Igrave', 'Iacute', 'Icirc', 'Iuml',
    'ETH', 'Ntilde', 'Ograve', 'Oacute', 'Ocirc', 'Otilde', 'Ouml', 'times',
    'Oslash', 'Ugrave', 'Uacute', 'Ucirc', 'Uuml', 'Yacute', 'THORN', 'szlig',
    'agrave', 'aacute', 'acirc', 'atilde', 'auml', 'aring', 'aelig', 'ccedil',
    'egrave', 'eacute', 'ecirc', 'euml', 'igrave', 'iacute', 'icirc', 'iuml',
    'eth', 'ntilde', 'ograve', 'oacute', 'ocirc', 'otilde', 'ouml', 'divide',
    'oslash', 'ugrave', 'uacute', 'ucirc', 'uuml', 'yacute', 'thorn', 'yuml');

Var
  Root : PNode;
  DocTitle, BaseUrl, RefreshUrl : String;
  ParseTrunc : Boolean;

Function EntityCode(N : String) : LongInt;
Var K : LongInt; L : String;
Begin
  EntityCode := -1;
  For K := 0 To 63 Do
    If EntL1[K] = N Then
    Begin
      EntityCode := 192 + K;
      Exit;
    End;
  L := LowStr(N);
  If L = 'nbsp' Then EntityCode := 160
  Else If L = 'amp' Then EntityCode := 38
  Else If L = 'lt' Then EntityCode := 60
  Else If L = 'gt' Then EntityCode := 62
  Else If L = 'quot' Then EntityCode := 34
  Else If L = 'apos' Then EntityCode := 39
  Else If L = 'copy' Then EntityCode := 169
  Else If L = 'reg' Then EntityCode := 174
  Else If L = 'trade' Then EntityCode := $2122
  Else If L = 'hellip' Then EntityCode := $2026
  Else If L = 'mdash' Then EntityCode := $2014
  Else If L = 'ndash' Then EntityCode := $2013
  Else If L = 'laquo' Then EntityCode := 171
  Else If L = 'raquo' Then EntityCode := 187
  Else If L = 'lsquo' Then EntityCode := $2018
  Else If L = 'rsquo' Then EntityCode := $2019
  Else If L = 'ldquo' Then EntityCode := $201C
  Else If L = 'rdquo' Then EntityCode := $201D
  Else If L = 'bull' Then EntityCode := $2022
  Else If L = 'middot' Then EntityCode := 183
  Else If L = 'deg' Then EntityCode := 176
  Else If L = 'euro' Then EntityCode := $20AC
  Else If L = 'pound' Then EntityCode := 163
  Else If L = 'yen' Then EntityCode := 165
  Else If L = 'cent' Then EntityCode := 162
  Else If L = 'sect' Then EntityCode := 167
  Else If L = 'para' Then EntityCode := 182
  Else If L = 'shy' Then EntityCode := 173
  Else If L = 'iexcl' Then EntityCode := 161
  Else If L = 'iquest' Then EntityCode := 191
  Else If L = 'plusmn' Then EntityCode := 177
  Else If L = 'frac12' Then EntityCode := 189
  Else If L = 'frac14' Then EntityCode := 188
  Else If L = 'sup2' Then EntityCode := 178
  Else If L = 'micro' Then EntityCode := 181
  Else If L = 'ordf' Then EntityCode := 170
  Else If L = 'ordm' Then EntityCode := 186
  Else If L = 'not' Then EntityCode := 172
  Else If L = 'larr' Then EntityCode := $2190
  Else If L = 'rarr' Then EntityCode := $2192
  Else If L = 'uarr' Then EntityCode := $2191
  Else If L = 'darr' Then EntityCode := $2193
  Else If L = 'ensp' Then EntityCode := $2002
  Else If L = 'emsp' Then EntityCode := $2003
  Else If L = 'thinsp' Then EntityCode := $2009
  Else If L = 'zwnj' Then EntityCode := $200C
  Else If L = 'zwj' Then EntityCode := $200D
  Else If L = 'oelig' Then EntityCode := $0153
  Else If L = 'le' Then EntityCode := $2264
  Else If L = 'ge' Then EntityCode := $2265;
End;

{ decode les entites de Src[0..N-1] vers Dst (au plus N octets) ;
  rend la longueur ecrite }
Function DecodeTo(Src, N, Dst : LongInt) : LongInt;
Var I, O, J, C, D, Cp : LongInt; Nm : String; Hex, Ok : Boolean;
Begin
  I := 0; O := 0;
  While I < N Do
  Begin
    C := RdB(Src + I);
    If C <> 38 Then
    Begin
      WrB(Dst + O, C);
      Inc(O); Inc(I);
    End
    Else
    Begin
      { &nom; &#nnn; &#xhh; (le ; final est facultatif pour les nombres) }
      J := I + 1; Nm := '';
      While (J < N) And (J - I <= 10) And (RdB(Src + J) <> 59) And (Chr(RdB(Src + J)) In ['a'..'z', 'A'..'Z', '0'..'9', '#']) Do
      Begin
        Nm := Nm + Chr(RdB(Src + J));
        Inc(J);
      End;
      Cp := -1;
      If (Length(Nm) >= 2) And (Nm[1] = '#') Then
      Begin
        Hex := (Nm[2] = 'x') Or (Nm[2] = 'X');
        If Hex Then D := 3 Else D := 2;
        Cp := 0; Ok := D <= Length(Nm);
        While Ok And (D <= Length(Nm)) Do
        Begin
          If Hex And (HexDigit(Nm[D]) >= 0) Then Cp := Cp * 16 + HexDigit(Nm[D])
          Else If (Not Hex) And (Nm[D] In ['0'..'9']) Then Cp := Cp * 10 + Ord(Nm[D]) - 48
          Else Ok := False;
          If Cp > $10FFFF Then Ok := False;
          Inc(D);
        End;
        If Not Ok Then Cp := -1;
      End
      Else If (Nm <> '') And (J < N) And (RdB(Src + J) = 59) Then Cp := EntityCode(Nm)
      Else If (Nm = 'amp') Or (Nm = 'nbsp') Or (Nm = 'lt') Or (Nm = 'gt') Or (Nm = 'quot') Then Cp := EntityCode(Nm);
      If Cp >= 0 Then
      Begin
        Cp := UniToCp(Cp);
        If Cp <> 0 Then
        Begin
          WrB(Dst + O, Cp);
          Inc(O);
        End;
        I := J;
        If (I < N) And (RdB(Src + I) = 59) Then Inc(I);
      End
      Else
      Begin
        WrB(Dst + O, 38);
        Inc(O); Inc(I);
      End;
    End;
  End;
  DecodeTo := O;
End;

Function TagOf(N : String) : LongInt;
Var T : LongInt;
Begin
  T := TAG_UNKNOWN;
  If N = 'a' Then T := TAG_A
  Else If N = 'p' Then T := TAG_P
  Else If N = 'div' Then T := TAG_DIV
  Else If N = 'span' Then T := TAG_SPAN
  Else If N = 'br' Then T := TAG_BR
  Else If N = 'img' Then T := TAG_IMG
  Else If N = 'td' Then T := TAG_TD
  Else If N = 'tr' Then T := TAG_TR
  Else If N = 'th' Then T := TAG_TH
  Else If N = 'table' Then T := TAG_TABLE
  Else If N = 'li' Then T := TAG_LI
  Else If N = 'ul' Then T := TAG_UL
  Else If N = 'ol' Then T := TAG_OL
  Else If N = 'b' Then T := TAG_B
  Else If N = 'i' Then T := TAG_I
  Else If N = 'u' Then T := TAG_U
  Else If N = 'font' Then T := TAG_FONT
  Else If N = 'strong' Then T := TAG_STRONG
  Else If N = 'em' Then T := TAG_EM
  Else If N = 'input' Then T := TAG_INPUT
  Else If N = 'form' Then T := TAG_FORM
  Else If N = 'option' Then T := TAG_OPTION
  Else If N = 'select' Then T := TAG_SELECT
  Else If N = 'textarea' Then T := TAG_TEXTAREA
  Else If N = 'button' Then T := TAG_BUTTON
  Else If N = 'label' Then T := TAG_LABEL
  Else If N = 'h1' Then T := TAG_H1
  Else If N = 'h2' Then T := TAG_H2
  Else If N = 'h3' Then T := TAG_H3
  Else If N = 'h4' Then T := TAG_H4
  Else If N = 'h5' Then T := TAG_H5
  Else If N = 'h6' Then T := TAG_H6
  Else If N = 'hr' Then T := TAG_HR
  Else If N = 'center' Then T := TAG_CENTER
  Else If N = 'pre' Then T := TAG_PRE
  Else If N = 'code' Then T := TAG_CODE
  Else If N = 'tt' Then T := TAG_CODE
  Else If N = 'kbd' Then T := TAG_KBD
  Else If N = 'samp' Then T := TAG_SAMP
  Else If N = 'blockquote' Then T := TAG_BLOCKQUOTE
  Else If N = 'dl' Then T := TAG_DL
  Else If N = 'dt' Then T := TAG_DT
  Else If N = 'dd' Then T := TAG_DD
  Else If N = 'thead' Then T := TAG_THEAD
  Else If N = 'tbody' Then T := TAG_TBODY
  Else If N = 'tfoot' Then T := TAG_TFOOT
  Else If N = 'caption' Then T := TAG_CAPTION
  Else If N = 'col' Then T := TAG_COL
  Else If N = 'colgroup' Then T := TAG_COLGROUP
  Else If N = 'html' Then T := TAG_HTML
  Else If N = 'head' Then T := TAG_HEAD
  Else If N = 'body' Then T := TAG_BODY
  Else If N = 'title' Then T := TAG_TITLE
  Else If N = 'meta' Then T := TAG_META
  Else If N = 'link' Then T := TAG_LINK
  Else If N = 'style' Then T := TAG_STYLE
  Else If N = 'script' Then T := TAG_SCRIPT
  Else If N = 'noscript' Then T := TAG_NOSCRIPT
  Else If N = 'base' Then T := TAG_BASE
  Else If N = 'template' Then T := TAG_TEMPLATE
  Else If N = 'section' Then T := TAG_SECTION
  Else If N = 'article' Then T := TAG_ARTICLE
  Else If N = 'nav' Then T := TAG_NAV
  Else If N = 'aside' Then T := TAG_ASIDE
  Else If N = 'header' Then T := TAG_HEADER
  Else If N = 'footer' Then T := TAG_FOOTER
  Else If N = 'main' Then T := TAG_MAIN
  Else If N = 'small' Then T := TAG_SMALL
  Else If N = 'big' Then T := TAG_BIG
  Else If N = 's' Then T := TAG_S
  Else If N = 'strike' Then T := TAG_STRIKE
  Else If N = 'del' Then T := TAG_DEL
  Else If N = 'ins' Then T := TAG_INS
  Else If N = 'sub' Then T := TAG_SUB
  Else If N = 'sup' Then T := TAG_SUP
  Else If N = 'mark' Then T := TAG_MARK
  Else If N = 'abbr' Then T := TAG_ABBR
  Else If N = 'acronym' Then T := TAG_ABBR
  Else If N = 'cite' Then T := TAG_CITE
  Else If N = 'dfn' Then T := TAG_DFN
  Else If N = 'var' Then T := TAG_VAR
  Else If N = 'q' Then T := TAG_Q
  Else If N = 'address' Then T := TAG_ADDRESS
  Else If N = 'figure' Then T := TAG_FIGURE
  Else If N = 'figcaption' Then T := TAG_FIGCAPTION
  Else If N = 'fieldset' Then T := TAG_FIELDSET
  Else If N = 'legend' Then T := TAG_LEGEND
  Else If N = 'optgroup' Then T := TAG_OPTGROUP
  Else If N = 'iframe' Then T := TAG_IFRAME
  Else If N = 'frame' Then T := TAG_IFRAME
  Else If N = 'embed' Then T := TAG_EMBED
  Else If N = 'object' Then T := TAG_OBJECT
  Else If N = 'video' Then T := TAG_VIDEO
  Else If N = 'audio' Then T := TAG_AUDIO
  Else If N = 'canvas' Then T := TAG_CANVAS
  Else If N = 'svg' Then T := TAG_SVG
  Else If N = 'picture' Then T := TAG_PICTURE
  Else If N = 'menu' Then T := TAG_MENU
  Else If N = 'details' Then T := TAG_DETAILS
  Else If N = 'summary' Then T := TAG_SUMMARY
  Else If N = 'dialog' Then T := TAG_DIALOG
  Else If N = 'time' Then T := TAG_TIME
  Else If N = 'wbr' Then T := TAG_WBR
  Else If N = 'map' Then T := TAG_MAP
  Else If N = 'area' Then T := TAG_AREA;
  TagOf := T;
End;

Function IsVoid(N : String) : Boolean;
Begin
  IsVoid := (N = 'br') Or (N = 'img') Or (N = 'input') Or (N = 'hr') Or (N = 'meta') Or (N = 'link') Or
            (N = 'col') Or (N = 'area') Or (N = 'base') Or (N = 'embed') Or (N = 'param') Or
            (N = 'source') Or (N = 'track') Or (N = 'wbr') Or (N = 'keygen') Or (N = 'frame') Or
            (N = 'basefont') Or (N = 'isindex');
End;

{ elements de bloc (un <p> ouvert se ferme devant eux) }
Function ClosesP(T : LongInt) : Boolean;
Begin
  ClosesP := (T = TAG_P) Or (T = TAG_DIV) Or (T = TAG_UL) Or (T = TAG_OL) Or (T = TAG_DL) Or
             (T = TAG_TABLE) Or ((T >= TAG_H1) And (T <= TAG_H6)) Or (T = TAG_PRE) Or (T = TAG_BLOCKQUOTE) Or
             (T = TAG_FORM) Or (T = TAG_HR) Or (T = TAG_SECTION) Or (T = TAG_ARTICLE) Or (T = TAG_NAV) Or
             (T = TAG_ASIDE) Or (T = TAG_HEADER) Or (T = TAG_FOOTER) Or (T = TAG_MAIN) Or (T = TAG_ADDRESS) Or
             (T = TAG_FIELDSET) Or (T = TAG_FIGURE) Or (T = TAG_CENTER) Or (T = TAG_MENU) Or (T = TAG_DETAILS);
End;

Function NewNode(Kind : LongInt) : PNode;
Var N : PNode;
Begin
  N := Pointer(ArAlloc(SizeOf(TNode)));
  If N <> Nil Then N^.Kind := Kind;
  NewNode := N;
End;

Procedure AppendChild(P, C : PNode);
Begin
  If (P = Nil) Or (C = Nil) Then Exit;
  C^.Parent := P;
  If P^.Last = Nil Then P^.First := C Else P^.Last^.Next := C;
  P^.Last := C;
End;

Function SrcCh(I : LongInt) : LongInt;
Begin
  If (I < 0) Or (I >= SrcLen) Then SrcCh := 0 Else SrcCh := RdB(SrcBuf + I);
End;

Function IsSpaceC(C : LongInt) : Boolean;
Begin
  IsSpaceC := (C = 32) Or (C = 9) Or (C = 10) Or (C = 13) Or (C = 12);
End;

{ noeud texte a partir de Src[I..J-1] (entites decodees si Dec) }
Function MakeText(I, J : LongInt; Dec : Boolean) : PNode;
Var N : PNode; A : LongInt;
Begin
  MakeText := Nil;
  If J <= I Then Exit;
  N := NewNode(NODE_TEXT);
  If N = Nil Then Exit;
  A := ArAlloc(J - I + 1);
  If A = 0 Then Exit;
  If Dec Then N^.TLen := DecodeTo(SrcBuf + I, J - I, A)
  Else
  Begin
    MemCopy(SrcBuf + I, A, J - I);
    N^.TLen := J - I;
  End;
  N^.Txt := A;
  MakeText := N;
End;

{ valeur d'attribut : Src[I..J-1] decode dans l'arene }
Procedure AddAttr(N : PNode; Nm : String; I, J : LongInt);
Var A : PAttr; P : LongInt;
Begin
  If N = Nil Then Exit;
  A := Pointer(ArAlloc(SizeOf(TAttr)));
  If A = Nil Then Exit;
  A^.Name := Nm;
  If J > I Then
  Begin
    P := ArAlloc(J - I + 1);
    If P <> 0 Then
    Begin
      A^.Val := P;
      A^.VLen := DecodeTo(SrcBuf + I, J - I, P);
    End;
  End;
  A^.Next := N^.Attr;
  N^.Attr := A;
End;

Function FindAttr(N : PNode; Nm : String) : PAttr;
Var A : PAttr;
Begin
  FindAttr := Nil;
  If N = Nil Then Exit;
  A := N^.Attr;
  While A <> Nil Do
  Begin
    If A^.Name = Nm Then
    Begin
      FindAttr := A;
      Exit;
    End;
    A := A^.Next;
  End;
End;

Function GetAttr(N : PNode; Nm : String) : String;
Var A : PAttr; S : String; K : LongInt;
Begin
  A := FindAttr(N, Nm);
  If A = Nil Then GetAttr := ''
  Else
  Begin
    S := ArGet(A^.Val, A^.VLen);
    { retours de ligne et tabulations dans une valeur -> espaces }
    For K := 1 To Length(S) Do
      If S[K] < ' ' Then S[K] := ' ';
    GetAttr := S;
  End;
End;

Function HasAttr(N : PNode; Nm : String) : Boolean;
Begin
  HasAttr := FindAttr(N, Nm) <> Nil;
End;

{ recherche la fin d'un element de texte brut : "</nom" (casse
  ignoree) a partir de I ; rend la position du "<" ou SrcLen }
Function FindRawEnd(I : LongInt; Nm : String) : LongInt;
Var K, L : LongInt; Ok : Boolean;
Begin
  L := Length(Nm);
  While I < SrcLen Do
  Begin
    If (SrcCh(I) = 60) And (SrcCh(I + 1) = 47) Then
    Begin
      Ok := True;
      For K := 1 To L Do
        If (SrcCh(I + 1 + K) Or $20) <> Ord(Nm[K]) Then Ok := False;
      If Ok And Not (Chr(SrcCh(I + 2 + L) Or $20) In ['a'..'z', '0'..'9']) Then
      Begin
        FindRawEnd := I;
        Exit;
      End;
    End;
    Inc(I);
  End;
  FindRawEnd := SrcLen;
End;

{ les noeuds ouverts : Stack[0..Depth] (Stack[0] : racine) }
Var
  Stack : Array[0..MAX_DEPTH + 1] Of PNode;
  Depth : LongInt;

{ ferme jusqu'a l'element de nom T (compris), sans traverser les limites
  Lim (cellules, tableaux) ; faux si absent }
Function CloseTo(T : String; Lim : Boolean) : Boolean;
Var K, Tg : LongInt;
Begin
  CloseTo := False;
  K := Depth;
  While K >= 1 Do
  Begin
    If Stack[K]^.Name = T Then
    Begin
      Depth := K - 1;
      CloseTo := True;
      Exit;
    End;
    Tg := Stack[K]^.Tag;
    If Lim And ((Tg = TAG_TD) Or (Tg = TAG_TH) Or (Tg = TAG_TABLE) Or (Tg = TAG_BUTTON)) Then Exit;
    Dec(K);
  End;
End;

{ un element de nom N est-il ouvert (sans traverser une table) ? }
Function IsOpen(T : String) : Boolean;
Var K : LongInt;
Begin
  IsOpen := False;
  For K := Depth DownTo 1 Do
  Begin
    If Stack[K]^.Name = T Then
    Begin
      IsOpen := True;
      Exit;
    End;
    If (Stack[K]^.Tag = TAG_TABLE) Or (Stack[K]^.Tag = TAG_TD) Or (Stack[K]^.Tag = TAG_TH) Then Exit;
  End;
End;

{ fermetures implicites avant l'ouverture de Tg }
Procedure ImplicitClose(Tg : LongInt);
Begin
  If ClosesP(Tg) And IsOpen('p') Then Dummy := Ord(CloseTo('p', True));
  Case Tg Of
    TAG_LI : If IsOpen('li') Then Dummy := Ord(CloseTo('li', True));
    TAG_DT, TAG_DD :
      Begin
        If IsOpen('dt') Then Dummy := Ord(CloseTo('dt', True));
        If IsOpen('dd') Then Dummy := Ord(CloseTo('dd', True));
      End;
    TAG_OPTION :
      If (Depth >= 1) And (Stack[Depth]^.Tag = TAG_OPTION) Then Dec(Depth);
    TAG_TR :
      Begin
        If IsOpen('td') Then Dummy := Ord(CloseTo('td', False));
        If IsOpen('th') Then Dummy := Ord(CloseTo('th', False));
        If IsOpen('tr') Then Dummy := Ord(CloseTo('tr', True));
      End;
    TAG_TD, TAG_TH :
      Begin
        If IsOpen('td') Then Dummy := Ord(CloseTo('td', False))
        Else If IsOpen('th') Then Dummy := Ord(CloseTo('th', False));
      End;
    TAG_THEAD, TAG_TBODY, TAG_TFOOT :
      Begin
        If IsOpen('td') Then Dummy := Ord(CloseTo('td', False));
        If IsOpen('th') Then Dummy := Ord(CloseTo('th', False));
        If IsOpen('tr') Then Dummy := Ord(CloseTo('tr', True));
        If IsOpen('thead') Then Dummy := Ord(CloseTo('thead', True));
        If IsOpen('tbody') Then Dummy := Ord(CloseTo('tbody', True));
        If IsOpen('tfoot') Then Dummy := Ord(CloseTo('tfoot', True));
      End;
  End;
End;

{ texte blanc significatif ? (pas directement dans un tableau, une
  liste, une liste deroulante ou l'en-tete) }
Function KeepBlank : Boolean;
Var T : LongInt;
Begin
  T := Stack[Depth]^.Tag;
  KeepBlank := Not ((T = TAG_TABLE) Or (T = TAG_TR) Or (T = TAG_TBODY) Or (T = TAG_THEAD) Or
                    (T = TAG_TFOOT) Or (T = TAG_UL) Or (T = TAG_OL) Or (T = TAG_DL) Or (T = TAG_SELECT) Or
                    (T = TAG_HEAD) Or (T = TAG_HTML) Or (Depth = 0));
End;

Procedure ParseDocument;
Var I, J, K, Q, Tg, Ve, RefreshCount : LongInt;
    Nm, An : String; N, T : PNode; SelfClose, AllBlank : Boolean; C : LongInt;
Begin
  Root := NewNode(NODE_ELEM);
  If Root = Nil Then Exit;
  Root^.Name := '#document';
  Root^.Tag := TAG_HTML;
  Stack[0] := Root; Depth := 0;
  DocTitle := ''; RefreshUrl := ''; ParseTrunc := False; RefreshCount := 0;
  I := 0;
  While I < SrcLen Do
  Begin
    If ArFull Then
    Begin
      ParseTrunc := True;
      Break;
    End;
    { texte jusqu'au prochain "<" suivi d'une lettre, de "/" ou de "!" }
    J := I;
    While J < SrcLen Do
    Begin
      If SrcCh(J) = 60 Then
      Begin
        C := SrcCh(J + 1);
        If (Chr(C Or $20) In ['a'..'z']) Or (C = 47) Or (C = 33) Or (C = 63) Then Break;
      End;
      Inc(J);
    End;
    If J > I Then
    Begin
      AllBlank := True;
      For K := I To J - 1 Do
        If Not IsSpaceC(SrcCh(K)) Then
        Begin
          AllBlank := False;
          Break;
        End;
      If Not AllBlank Then AppendChild(Stack[Depth], MakeText(I, J, True))
      Else If KeepBlank And (Stack[Depth]^.Last <> Nil) Then
      Begin
        { un seul espace entre deux elements en ligne }
        N := NewNode(NODE_TEXT);
        If N <> Nil Then
        Begin
          N^.Txt := ArStr(' ');
          N^.TLen := 1;
          AppendChild(Stack[Depth], N);
        End;
      End;
    End;
    I := J;
    If I >= SrcLen Then Break;
    { I sur "<" }
    C := SrcCh(I + 1);
    If C = 33 Then
    Begin
      { <!-- commentaire -->, <!DOCTYPE>, <![CDATA[ ]]> }
      If (SrcCh(I + 2) = 45) And (SrcCh(I + 3) = 45) Then
      Begin
        K := I + 4;
        While (K < SrcLen) And Not ((SrcCh(K) = 45) And (SrcCh(K + 1) = 45) And (SrcCh(K + 2) = 62)) Do Inc(K);
        I := K + 3;
      End
      Else
      Begin
        K := I + 2;
        While (K < SrcLen) And (SrcCh(K) <> 62) Do Inc(K);
        I := K + 1;
      End;
      Continue;
    End;
    If C = 63 Then
    Begin
      { <?xml ...?> }
      K := I + 2;
      While (K < SrcLen) And (SrcCh(K) <> 62) Do Inc(K);
      I := K + 1;
      Continue;
    End;
    If C = 47 Then
    Begin
      { balise fermante }
      K := I + 2; Nm := '';
      While (K < SrcLen) And Not IsSpaceC(SrcCh(K)) And (SrcCh(K) <> 62) Do
      Begin
        If Length(Nm) < 20 Then Nm := Nm + Chr(SrcCh(K) Or $20);
        Inc(K);
      End;
      While (K < SrcLen) And (SrcCh(K) <> 62) Do Inc(K);
      I := K + 1;
      Tg := TagOf(Nm);
      If (Tg = TAG_TD) Or (Tg = TAG_TH) Or (Tg = TAG_TR) Or (Tg = TAG_TABLE) Or (Tg = TAG_TBODY) Or
         (Tg = TAG_THEAD) Or (Tg = TAG_TFOOT) Then Dummy := Ord(CloseTo(Nm, False))
      Else If (Nm = 'p') And Not IsOpen('p') Then
      Begin
        { </p> sans <p> : un paragraphe vide }
        N := NewNode(NODE_ELEM);
        If N <> Nil Then
        Begin
          N^.Name := 'p'; N^.Tag := TAG_P;
          AppendChild(Stack[Depth], N);
        End;
      End
      Else If (Nm = 'br') Then
      Begin
        N := NewNode(NODE_ELEM);
        If N <> Nil Then
        Begin
          N^.Name := 'br'; N^.Tag := TAG_BR;
          AppendChild(Stack[Depth], N);
        End;
      End
      Else Dummy := Ord(CloseTo(Nm, True));
      Continue;
    End;
    { balise ouvrante <nom attributs> }
    K := I + 1; Nm := '';
    While (K < SrcLen) And Not IsSpaceC(SrcCh(K)) And (SrcCh(K) <> 62) And (SrcCh(K) <> 47) Do
    Begin
      If Length(Nm) < 20 Then Nm := Nm + Chr(SrcCh(K) Or $20);
      Inc(K);
    End;
    Tg := TagOf(Nm);
    ImplicitClose(Tg);
    N := NewNode(NODE_ELEM);
    If N = Nil Then
    Begin
      ParseTrunc := True;
      Break;
    End;
    N^.Name := Nm; N^.Tag := Tg;
    { attributs }
    SelfClose := False;
    Repeat
      While (K < SrcLen) And (IsSpaceC(SrcCh(K)) Or (SrcCh(K) = 47)) Do
      Begin
        If SrcCh(K) = 47 Then SelfClose := True;
        Inc(K);
      End;
      If (K >= SrcLen) Or (SrcCh(K) = 62) Then Break;
      SelfClose := False;
      An := '';
      While (K < SrcLen) And Not IsSpaceC(SrcCh(K)) And (SrcCh(K) <> 62) And (SrcCh(K) <> 61) And
            Not ((SrcCh(K) = 47) And (SrcCh(K + 1) = 62)) Do
      Begin
        If Length(An) < 30 Then An := An + Chr(SrcCh(K) Or $20);
        Inc(K);
      End;
      While (K < SrcLen) And IsSpaceC(SrcCh(K)) Do Inc(K);
      If SrcCh(K) = 61 Then
      Begin
        Inc(K);
        While (K < SrcLen) And IsSpaceC(SrcCh(K)) Do Inc(K);
        Q := SrcCh(K);
        If (Q = 34) Or (Q = 39) Then
        Begin
          J := K + 1;
          While (J < SrcLen) And (SrcCh(J) <> Q) And (J - K < 16384) Do Inc(J);
          If SrcCh(J) <> Q Then
          Begin
            { guillemet non ferme : la valeur s'arrete au ">" }
            J := K + 1;
            While (J < SrcLen) And (SrcCh(J) <> 62) Do Inc(J);
            AddAttr(N, An, K + 1, J);
            K := J;
          End
          Else
          Begin
            AddAttr(N, An, K + 1, J);
            K := J + 1;
          End;
        End
        Else
        Begin
          J := K;
          While (J < SrcLen) And Not IsSpaceC(SrcCh(J)) And (SrcCh(J) <> 62) Do Inc(J);
          AddAttr(N, An, K, J);
          K := J;
        End;
      End
      Else If An <> '' Then AddAttr(N, An, K, K)
      Else Inc(K);
    Until K >= SrcLen;
    I := K + 1;
    AppendChild(Stack[Depth], N);
    { balises speciales }
    Case Tg Of
      TAG_BASE :
        If GetAttr(N, 'href') <> '' Then BaseUrl := ResolveUrl(BaseUrl, GetAttr(N, 'href'));
      TAG_META :
        If (LowStr(GetAttr(N, 'http-equiv')) = 'refresh') And (RefreshCount = 0) Then
        Begin
          An := GetAttr(N, 'content');
          J := Pos('url=', LowStr(An));
          If (J > 0) And (SVal(An, 99) <= 5) Then
          Begin
            An := TrimS(Copy(An, J + 4, 255));
            If (Length(An) > 0) And ((An[1] = '''') Or (An[1] = '"')) Then Delete(An, 1, 1);
            If (Length(An) > 0) And ((An[Length(An)] = '''') Or (An[Length(An)] = '"')) Then
              Delete(An, Length(An), 1);
            RefreshUrl := An;
            Inc(RefreshCount);
          End;
        End;
    End;
    { contenu brut : script, style, textarea, title, xmp }
    If (Tg = TAG_SCRIPT) Or (Tg = TAG_STYLE) Or (Tg = TAG_TEXTAREA) Or (Tg = TAG_TITLE) Or (Nm = 'xmp') Or
       (Nm = 'plaintext') Then
    Begin
      If SelfClose Then Continue;
      Ve := FindRawEnd(I, Nm);
      If Tg = TAG_TITLE Then
      Begin
        T := MakeText(I, Ve, True);
        If T <> Nil Then
        Begin
          AppendChild(N, T);
          If DocTitle = '' Then DocTitle := TrimS(ArGet(T^.Txt, T^.TLen));
        End;
      End
      Else AppendChild(N, MakeText(I, Ve, (Tg <> TAG_STYLE) And (Tg <> TAG_SCRIPT)));
      { sauter </nom> }
      K := Ve;
      While (K < SrcLen) And (SrcCh(K) <> 62) Do Inc(K);
      I := K + 1;
      Continue;
    End;
    { descendre dans l'element (sauf vide, auto-ferme ou trop profond) }
    If Not IsVoid(Nm) And Not SelfClose And (Depth < MAX_DEPTH) Then
    Begin
      Inc(Depth);
      Stack[Depth] := N;
    End;
  End;
End;

{ texte d'un noeud et de ses descendants (255 caracteres au plus) }
Function NodeText(N : PNode) : String;
Var S : String; C : PNode; K : LongInt;
Begin
  S := '';
  If N = Nil Then
  Begin
    NodeText := '';
    Exit;
  End;
  If N^.Kind = NODE_TEXT Then S := ArGet(N^.Txt, N^.TLen)
  Else
  Begin
    C := N^.First;
    While (C <> Nil) And (Length(S) < 250) Do
    Begin
      If C^.Kind = NODE_TEXT Then S := S + ArGet(C^.Txt, MinI(C^.TLen, 250 - Length(S)))
      Else If C^.Tag <> TAG_SCRIPT Then S := S + NodeText(C);
      C := C^.Next;
    End;
  End;
  For K := 1 To Length(S) Do
    If S[K] < ' ' Then S[K] := ' ';
  NodeText := S;
End;

{ ==================================================================== }
{ Feuilles de style (d'apres le parseur CSS du navigateur d'origine,    }
{ restreint aux proprietes utiles a l'affichage)                        }
{ ==================================================================== }

Type
  { regle : selecteur (jusqu'a 4 composes, du plus a droite au plus a
    gauche) et style }
  PRule = ^TRule;
  TRule = Record
    NPart : Byte;
    PTag : Array[0..3] Of String[15];
    PId : Array[0..3] Of String[23];
    PCls : Array[0..3] Of String[23];
    PCls2 : Array[0..3] Of String[23];
    Spec, Order : LongInt;
    Scope : PNode;                { cadre (iframe) de la feuille ; Nil : la page }
    St : TStyle;
  End;

Var
  Rules : Array[0..MAX_CSS - 1] Of PRule;
  NRules : LongInt;
  CssScope : PNode;               { cadre dont on lit les feuilles (Nil : la page) }

{ cadre (iframe) qui contient le noeud ; Nil : la page elle-meme }
Function IframeOf(N : PNode) : PNode;
Begin
  IframeOf := Nil;
  If N = Nil Then Exit;
  N := N^.Parent;
  While N <> Nil Do
  Begin
    If (N^.Kind = NODE_ELEM) And (N^.Tag = TAG_IFRAME) Then
    Begin
      IframeOf := N;
      Exit;
    End;
    N := N^.Parent;
  End;
End;

{ couleur CSS / HTML -> RGB ; -1 si inconnue ou transparente }
Function ParseColor(S : String) : LongInt;
Var K, R, G, B, N : LongInt; T : String;
Begin
  ParseColor := -1;
  S := LowStr(TrimS(S));
  K := Pos('!', S);
  If K > 0 Then S := TrimS(Copy(S, 1, K - 1));
  If S = '' Then Exit;
  If (S[1] <> '#') And (Length(S) In [6, 3]) Then
  Begin
    { couleur sans # (attributs HTML anciens) }
    N := 0;
    For K := 1 To Length(S) Do
      If HexDigit(S[K]) >= 0 Then Inc(N);
    If N = Length(S) Then S := '#' + S;
  End;
  If S[1] = '#' Then
  Begin
    Delete(S, 1, 1);
    For K := 1 To Length(S) Do
      If HexDigit(S[K]) < 0 Then Exit;
    If Length(S) = 3 Then
      ParseColor := (HexDigit(S[1]) * 17 Shl 16) Or (HexDigit(S[2]) * 17 Shl 8) Or (HexDigit(S[3]) * 17)
    Else If Length(S) >= 6 Then
      ParseColor := ((HexDigit(S[1]) * 16 + HexDigit(S[2])) Shl 16) Or ((HexDigit(S[3]) * 16 + HexDigit(S[4])) Shl 8) Or
                    (HexDigit(S[5]) * 16 + HexDigit(S[6]));
    Exit;
  End;
  If (Copy(S, 1, 4) = 'rgb(') Or (Copy(S, 1, 5) = 'rgba(') Then
  Begin
    T := Copy(S, Pos('(', S) + 1, 255);
    R := SVal(T, 0);
    K := Pos(',', T); If K > 0 Then Delete(T, 1, K) Else T := '';
    G := SVal(T, 0);
    K := Pos(',', T); If K > 0 Then Delete(T, 1, K) Else T := '';
    B := SVal(T, 0);
    ParseColor := (MinI(255, MaxI(0, R)) Shl 16) Or (MinI(255, MaxI(0, G)) Shl 8) Or MinI(255, MaxI(0, B));
    Exit;
  End;
  If S = 'black' Then ParseColor := $000000
  Else If S = 'white' Then ParseColor := $FFFFFF
  Else If S = 'red' Then ParseColor := $FF0000
  Else If S = 'green' Then ParseColor := $008000
  Else If S = 'blue' Then ParseColor := $0000FF
  Else If S = 'yellow' Then ParseColor := $FFFF00
  Else If (S = 'gray') Or (S = 'grey') Then ParseColor := $808080
  Else If S = 'silver' Then ParseColor := $C0C0C0
  Else If S = 'navy' Then ParseColor := $000080
  Else If S = 'maroon' Then ParseColor := $800000
  Else If S = 'purple' Then ParseColor := $800080
  Else If S = 'teal' Then ParseColor := $008080
  Else If S = 'olive' Then ParseColor := $808000
  Else If S = 'lime' Then ParseColor := $00FF00
  Else If (S = 'aqua') Or (S = 'cyan') Then ParseColor := $00FFFF
  Else If (S = 'fuchsia') Or (S = 'magenta') Then ParseColor := $FF00FF
  Else If S = 'orange' Then ParseColor := $FFA500
  Else If (S = 'lightgray') Or (S = 'lightgrey') Then ParseColor := $D3D3D3
  Else If (S = 'darkgray') Or (S = 'darkgrey') Then ParseColor := $A9A9A9
  Else If S = 'darkblue' Then ParseColor := $00008B
  Else If S = 'darkred' Then ParseColor := $8B0000
  Else If S = 'darkgreen' Then ParseColor := $006400
  Else If S = 'brown' Then ParseColor := $A52A2A
  Else If S = 'pink' Then ParseColor := $FFC0CB
  Else If S = 'gold' Then ParseColor := $FFD700
  Else If S = 'beige' Then ParseColor := $F5F5DC
  Else If S = 'ivory' Then ParseColor := $FFFFF0
  Else If S = 'whitesmoke' Then ParseColor := $F5F5F5
  Else If S = 'gainsboro' Then ParseColor := $DCDCDC
  Else If S = 'lightblue' Then ParseColor := $ADD8E6
  Else If S = 'lightyellow' Then ParseColor := $FFFFE0
  Else If S = 'steelblue' Then ParseColor := $4682B4
  Else If S = 'royalblue' Then ParseColor := $4169E1
  Else If S = 'dimgray' Then ParseColor := $696969;
End;

{ taille CSS -> taille HTML 1..7 }
{ longueur CSS en pels (px, em, rem, pt ; auto et % : 0) bornee a 0..96 }
Function CssLen(S : String) : LongInt;
Var L : String; K, V, F, D : LongInt;
Begin
  L := LowStr(TrimS(S));
  CssLen := 0;
  K := 1; V := 0; F := 0; D := 1;
  If (L = '') Or (L[1] = '-') Then Exit;
  While (K <= Length(L)) And (L[K] In ['0'..'9']) And (V < 10000) Do
  Begin
    V := V * 10 + Ord(L[K]) - 48; Inc(K);
  End;
  If (K <= Length(L)) And (L[K] = '.') Then
  Begin
    Inc(K);
    While (K <= Length(L)) And (L[K] In ['0'..'9']) Do
    Begin
      If D < 100 Then
      Begin
        F := F * 10 + Ord(L[K]) - 48; D := D * 10;
      End;
      Inc(K);
    End;
  End;
  If Pos('%', L) > 0 Then Exit;
  If Pos('em', L) > 0 Then V := V * 16 + (F * 16) Div D
  Else If Pos('pt', L) > 0 Then V := (V * 4) Div 3
  Else If Pos('ex', L) > 0 Then V := V * 8 + (F * 8) Div D;
  CssLen := MinI(600, V);
End;

{ "margin: a b c d" (1 a 4 valeurs) -> haut, droite, bas, gauche }
Procedure CssBox(V : String; Var T, R, B, L : LongInt);
Var W : Array[0..3] Of String; N, K : LongInt;
Begin
  N := 0; W[0] := ''; W[1] := ''; W[2] := ''; W[3] := '';
  V := TrimS(V);
  For K := 1 To Length(V) Do
  Begin
    If V[K] = ' ' Then
    Begin
      If (W[N] <> '') And (N < 3) Then Inc(N);
    End
    Else W[N] := W[N] + V[K];
  End;
  If W[N] = '' Then Dec(N);
  If N < 0 Then Exit;
  T := CssLen(W[0]);
  If N = 0 Then
  Begin
    R := T; B := T; L := T;
  End
  Else If N = 1 Then
  Begin
    B := T; R := CssLen(W[1]); L := R;
  End
  Else If N = 2 Then
  Begin
    R := CssLen(W[1]); L := R; B := CssLen(W[2]);
  End
  Else
  Begin
    R := CssLen(W[1]); B := CssLen(W[2]); L := CssLen(W[3]);
  End;
End;

Function CssSize(S : String) : LongInt;
Var V : LongInt; L : String;
Begin
  L := LowStr(TrimS(S));
  CssSize := 0;
  If (L = 'xx-small') Or (L = 'x-small') Then CssSize := 1
  Else If L = 'small' Then CssSize := 2
  Else If L = 'medium' Then CssSize := 3
  Else If L = 'large' Then CssSize := 4
  Else If L = 'x-large' Then CssSize := 5
  Else If L = 'xx-large' Then CssSize := 6
  Else
  Begin
    V := SVal(L, 0);
    If V <= 0 Then Exit;
    If Pos('em', L) > 0 Then V := V * 16
    Else If Pos('%', L) > 0 Then V := (V * 16) Div 100
    Else If Pos('pt', L) > 0 Then V := (V * 4) Div 3;
    If V <= 11 Then CssSize := 1
    Else If V <= 14 Then CssSize := 2
    Else If V <= 18 Then CssSize := 3
    Else If V <= 22 Then CssSize := 4
    Else If V <= 28 Then CssSize := 5
    Else If V <= 34 Then CssSize := 6
    Else CssSize := 7;
  End;
End;

{ --- ajouts CSS 2 : longueurs signees, largeurs (%, calc), fonds,
  bordures, positionnement, requetes @media --- }

Const
  NOLEN = -32768;                 { longueur "auto" }
  UNSET = -32769;                 { propriete absente }

Var
  CssBase : String;               { adresse de la feuille en cours (url()) }
  MediaW, MediaDW : LongInt;      { largeur de la vue et de l'ecran (@media) }

{ longueur signee en pels (px, em, rem, pt, ex, 0) ; faux : %, auto... }
Function CssLenS(S : String; Var V : LongInt) : Boolean;
Var L : String; K, I, F, D : LongInt; Neg : Boolean;
Begin
  CssLenS := False;
  L := LowStr(TrimS(S));
  If L = '' Then Exit;
  Neg := False;
  K := 1;
  If L[1] = '-' Then
  Begin
    Neg := True; K := 2;
  End
  Else If L[1] = '+' Then K := 2;
  I := 0; F := 0; D := 1;
  If (K > Length(L)) Or Not (L[K] In ['0'..'9', '.']) Then Exit;
  While (K <= Length(L)) And (L[K] In ['0'..'9']) And (I < 100000) Do
  Begin
    I := I * 10 + Ord(L[K]) - 48; Inc(K);
  End;
  If (K <= Length(L)) And (L[K] = '.') Then
  Begin
    Inc(K);
    While (K <= Length(L)) And (L[K] In ['0'..'9']) Do
    Begin
      If D < 1000 Then
      Begin
        F := F * 10 + Ord(L[K]) - 48; D := D * 10;
      End;
      Inc(K);
    End;
  End;
  L := Copy(L, K, 10);
  If (L = 'px') Or ((L = '') And (I = 0) And (F = 0)) Then V := I
  Else If (L = 'em') Or (L = 'rem') Then V := I * 16 + (F * 16) Div D
  Else If L = 'pt' Then V := (I * 4) Div 3 + (F * 4) Div (3 * D)
  Else If L = 'ex' Then V := I * 8 + (F * 8) Div D
  Else If L = 'vw' Then V := (I * MediaW) Div 100
  Else Exit;
  If V > 30000 Then V := 30000;
  If Neg Then V := -V;
  CssLenS := True;
End;

{ calc() et pourcentages : valeur lineaire Pm/10000 du conteneur + Px }
Var
  CcS : String;
  CcI : LongInt;
  CcOk : Boolean;

Procedure CcSkip;
Begin
  While (CcI <= Length(CcS)) And (CcS[CcI] = ' ') Do Inc(CcI);
End;

Procedure CcExpr(Var Pm, Px : LongInt); Forward;

Procedure CcFactor(Var Pm, Px : LongInt);
Var W : String; V : LongInt;
Begin
  Pm := 0; Px := 0;
  CcSkip;
  If CcI > Length(CcS) Then
  Begin
    CcOk := False;
    Exit;
  End;
  If CcS[CcI] = '(' Then
  Begin
    Inc(CcI);
    CcExpr(Pm, Px);
    CcSkip;
    If (CcI <= Length(CcS)) And (CcS[CcI] = ')') Then Inc(CcI) Else CcOk := False;
    Exit;
  End;
  If Copy(CcS, CcI, 5) = 'calc(' Then
  Begin
    CcI := CcI + 4;
    CcFactor(Pm, Px);
    Exit;
  End;
  W := '';
  While (CcI <= Length(CcS)) And (CcS[CcI] In ['0'..'9', '.', 'a'..'z', '%']) Do
  Begin
    W := W + CcS[CcI];
    Inc(CcI);
  End;
  If W = '' Then
  Begin
    CcOk := False;
    Exit;
  End;
  If W[Length(W)] = '%' Then Pm := (SVal(Copy(W, 1, Length(W) - 1), 0) * 100)
  Else If CssLenS(W, V) Then Px := V
  Else If SVal(W, -99999) <> -99999 Then Px := SVal(W, 0)
  Else CcOk := False;
End;

Procedure CcTerm(Var Pm, Px : LongInt);
Var Pm2, Px2, J : LongInt; Op : Char; W : String;
Begin
  CcFactor(Pm, Px);
  While CcOk Do
  Begin
    CcSkip;
    If (CcI > Length(CcS)) Or Not (CcS[CcI] In ['*', '/']) Then Exit;
    Op := CcS[CcI];
    Inc(CcI);
    CcSkip;
    { nombre nu }
    W := '';
    J := CcI;
    While (J <= Length(CcS)) And (CcS[J] In ['0'..'9']) Do
    Begin
      W := W + CcS[J];
      Inc(J);
    End;
    If W = '' Then
    Begin
      CcOk := False;
      Exit;
    End;
    CcI := J;
    Pm2 := SVal(W, 1);
    If Op = '*' Then
    Begin
      Pm := Pm * Pm2; Px := Px * Pm2;
    End
    Else If Pm2 <> 0 Then
    Begin
      Pm := Pm Div Pm2; Px := Px Div Pm2;
    End;
    Px2 := 0;
  End;
End;

Procedure CcExpr(Var Pm, Px : LongInt);
Var Pm2, Px2 : LongInt; Op : Char;
Begin
  CcTerm(Pm, Px);
  While CcOk Do
  Begin
    CcSkip;
    If (CcI > Length(CcS)) Or Not (CcS[CcI] In ['+', '-']) Then Exit;
    Op := CcS[CcI];
    Inc(CcI);
    CcTerm(Pm2, Px2);
    If Op = '+' Then
    Begin
      Pm := Pm + Pm2; Px := Px + Px2;
    End
    Else
    Begin
      Pm := Pm - Pm2; Px := Px - Px2;
    End;
  End;
End;

{ largeur CSS : px, %, calc() ; faux : auto ou inconnue }
Function CssWidth(S : String; Var Pm, Px : LongInt) : Boolean;
Var V : LongInt;
Begin
  CssWidth := False;
  S := LowStr(TrimS(S));
  Pm := 0; Px := 0;
  If (S = '') Or (S = 'auto') Or (S = 'inherit') Or (S = 'initial') Then Exit;
  If (Length(S) > 1) And (S[Length(S)] = '%') And (Pos('(', S) = 0) Then
  Begin
    Pm := SVal(Copy(S, 1, Length(S) - 1), 0) * 100;
    CssWidth := True;
    Exit;
  End;
  If CssLenS(S, V) Then
  Begin
    Px := V;
    CssWidth := True;
    Exit;
  End;
  If Copy(S, 1, 5) <> 'calc(' Then Exit;
  CcS := S; CcI := 1; CcOk := True;
  CcFactor(Pm, Px);
  CssWidth := CcOk;
End;

{ url(...) -> adresse complete dans l'arene (octet de longueur, texte) }
Function CssUrl(S : String) : LongInt;
Var K, A : LongInt; U : String;
Begin
  CssUrl := 0;
  K := Pos('url(', LowStr(S));
  If K = 0 Then Exit;
  U := Copy(S, K + 4, 255);
  K := Pos(')', U);
  If K > 0 Then U := Copy(U, 1, K - 1);
  U := TrimS(U);
  If (Length(U) >= 2) And ((U[1] = '"') Or (U[1] = '''')) Then U := Copy(U, 2, Length(U) - 2);
  If (U = '') Or (LowStr(Copy(U, 1, 5)) = 'data:') Then Exit;
  U := ResolveUrl(CssBase, U);
  A := ArAlloc(Length(U) + 2);
  If A = 0 Then Exit;
  WrB(A, Length(U));
  For K := 1 To Length(U) Do WrB(A + K, Ord(U[K]));
  CssUrl := A;
End;

{ mot K (0..) d'une valeur, url(...) gardee entiere }
Function CssWord(S : String; K : LongInt) : String;
Var I, N, D : LongInt; W : String;
Begin
  CssWord := '';
  N := 0; W := ''; D := 0;
  For I := 1 To Length(S) + 1 Do
  Begin
    If (I <= Length(S)) And (S[I] = '(') Then Inc(D);
    If (I <= Length(S)) And (S[I] = ')') And (D > 0) Then Dec(D);
    If (I > Length(S)) Or ((S[I] = ' ') And (D = 0)) Then
    Begin
      If W <> '' Then
      Begin
        If N = K Then
        Begin
          CssWord := W;
          Exit;
        End;
        Inc(N);
      End;
      W := '';
    End
    Else W := W + S[I];
  End;
End;

{ position de fond : mot-cle ou longueur ; NOLEN - pct pour les mots }
Function BgPosVal(W : String) : LongInt;
Var V : LongInt;
Begin
  W := LowStr(W);
  If (W = 'left') Or (W = 'top') Then BgPosVal := 0
  Else If W = 'center' Then BgPosVal := -1000050
  Else If (W = 'right') Or (W = 'bottom') Then BgPosVal := -1000100
  Else If (Length(W) > 1) And (W[Length(W)] = '%') Then BgPosVal := -1000000 - SVal(W, 0)
  Else If CssLenS(W, V) Then BgPosVal := V
  Else BgPosVal := 0;
End;

{ background-position "x y" }
Procedure BgPos(Var St : TStyle; L : String);
Var A, B : String;
Begin
  A := CssWord(L, 0); B := CssWord(L, 1);
  If B = '' Then B := 'center';
  If (LowStr(A) = 'top') Or (LowStr(A) = 'bottom') Then
  Begin
    St.BPy := BgPosVal(A); St.BPx := BgPosVal(B);
  End
  Else
  Begin
    St.BPx := BgPosVal(A); St.BPy := BgPosVal(B);
  End;
  St.HasBPos := 1;
End;

{ "background" : couleur, image, repetition, position }
Procedure CssBackground(Var St : TStyle; V, L : String; Short : Boolean);
Var K, C : LongInt; W, Ps : String;
Begin
  If Short Then
  Begin
    { la forme abregee remet a zero ce qu'elle ne dit pas }
    St.BImg := -1; St.BRep := 1; St.BPx := 0; St.BPy := 0; St.HasBPos := 1;
  End;
  Ps := '';
  K := 0;
  Repeat
    W := CssWord(V, K);
    If W = '' Then Break;
    L := LowStr(W);
    If Copy(L, 1, 4) = 'url(' Then
    Begin
      C := CssUrl(W);
      If C <> 0 Then St.BImg := C;
    End
    Else If L = 'none' Then St.BImg := -1
    Else If L = 'repeat' Then St.BRep := 1
    Else If L = 'repeat-x' Then St.BRep := 2
    Else If L = 'repeat-y' Then St.BRep := 3
    Else If L = 'no-repeat' Then St.BRep := 4
    Else If L = 'transparent' Then St.Back := -2
    Else If (L = 'left') Or (L = 'right') Or (L = 'top') Or (L = 'bottom') Or (L = 'center') Or
            (L[1] In ['0'..'9', '-']) Then
    Begin
      If Ps = '' Then Ps := L Else If Pos(' ', Ps) = 0 Then Ps := Ps + ' ' + L;
    End
    Else If (L = 'scroll') Or (L = 'fixed') Or (L = 'local') Or (Pos('/', L) > 0) Then
    Else
    Begin
      C := ParseColor(L);
      If C >= 0 Then St.Back := C;
    End;
    Inc(K);
  Until K > 12;
  If Ps <> '' Then BgPos(St, Ps);
End;

{ bordure : epaisseur, style, couleur ; Side 0..3 ou 4 (toutes) }
Procedure CssBorder(Var St : TStyle; V : String; Side : LongInt);
Var K, I, Wd, C : LongInt; W, L : String; HasW, HasC, NoneS : Boolean;
Begin
  HasW := False; HasC := False; NoneS := False; Wd := 3; C := -1;
  K := 0;
  Repeat
    W := CssWord(V, K);
    If W = '' Then Break;
    L := LowStr(W);
    If L = 'thin' Then
    Begin
      Wd := 1; HasW := True;
    End
    Else If L = 'medium' Then
    Begin
      Wd := 3; HasW := True;
    End
    Else If L = 'thick' Then
    Begin
      Wd := 5; HasW := True;
    End
    Else If CssLenS(L, I) Then
    Begin
      Wd := MaxI(0, MinI(I, 200)); HasW := True;
    End
    Else If (L = 'none') Or (L = 'hidden') Then NoneS := True
    Else If (L = 'solid') Or (L = 'dashed') Or (L = 'dotted') Or (L = 'double') Or (L = 'groove') Or
            (L = 'ridge') Or (L = 'inset') Or (L = 'outset') Then
    Else
    Begin
      C := ParseColor(L);
      If C >= 0 Then HasC := True;
    End;
    Inc(K);
  Until K > 6;
  If NoneS Then Wd := 0;
  If Not HasC Then C := 0;
  For I := 0 To 3 Do
    If (Side = 4) Or (Side = I) Then
    Begin
      St.BW[I] := Wd; St.BC[I] := C;
    End;
End;

{ 1 a 4 valeurs "haut droite bas gauche" (largeurs ou couleurs) }
Procedure CssQuad(V : String; Colors : Boolean; Var Q0, Q1, Q2, Q3 : LongInt);
Var W : Array[0..3] Of String; X : Array[0..3] Of LongInt; N, K : LongInt;
Begin
  N := 0;
  For K := 0 To 3 Do
  Begin
    W[K] := CssWord(V, K);
    If W[K] <> '' Then N := K + 1;
  End;
  If N = 0 Then Exit;
  If N = 1 Then
  Begin
    W[1] := W[0]; W[2] := W[0]; W[3] := W[0];
  End
  Else If N = 2 Then
  Begin
    W[2] := W[0]; W[3] := W[1];
  End
  Else If N = 3 Then W[3] := W[1];
  For K := 0 To 3 Do
  Begin
    If Colors Then X[K] := ParseColor(W[K])
    Else If LowStr(W[K]) = 'thin' Then X[K] := 1
    Else If LowStr(W[K]) = 'medium' Then X[K] := 3
    Else If LowStr(W[K]) = 'thick' Then X[K] := 5
    Else If Not CssLenS(W[K], X[K]) Then X[K] := -1;
  End;
  If X[0] >= 0 Then Q0 := X[0];
  If X[1] >= 0 Then Q1 := X[1];
  If X[2] >= 0 Then Q2 := X[2];
  If X[3] >= 0 Then Q3 := X[3];
End;

{ requete @media : types et caracteristiques (largeurs de la vue et de
  l'ecran, orientation) ; listes separees par des virgules }
Function MediaOne(Q : String) : Boolean;
Var K, J, V, Wv : LongInt; F, Nm, Vl : String; Neg, Ok : Boolean;
Begin
  Q := LowStr(TrimS(Q));
  Neg := False;
  If Copy(Q, 1, 4) = 'not ' Then
  Begin
    Neg := True; Q := TrimS(Copy(Q, 5, 255));
  End;
  If Copy(Q, 1, 5) = 'only ' Then Q := TrimS(Copy(Q, 6, 255));
  Ok := True;
  { type de media }
  If (Q <> '') And (Q[1] <> '(') Then
  Begin
    K := Pos(' ', Q);
    If K = 0 Then K := Length(Q) + 1;
    F := Copy(Q, 1, K - 1);
    If (F <> 'screen') And (F <> 'all') Then Ok := False;
    Q := TrimS(Copy(Q, K, 255));
    If Copy(Q, 1, 4) = 'and ' Then Q := TrimS(Copy(Q, 5, 255));
  End;
  { caracteristiques "(nom: valeur) and (...)" }
  While Ok And (Pos('(', Q) > 0) Do
  Begin
    K := Pos('(', Q); J := Pos(')', Q);
    If J < K Then Break;
    F := Copy(Q, K + 1, J - K - 1);
    Q := Copy(Q, J + 1, 255);
    K := Pos(':', F);
    If K = 0 Then
    Begin
      Nm := TrimS(F); Vl := '';
    End
    Else
    Begin
      Nm := TrimS(Copy(F, 1, K - 1)); Vl := TrimS(Copy(F, K + 1, 255));
    End;
    If Not CssLenS(Vl, V) Then V := SVal(Vl, 0);
    If Pos('device-', Nm) > 0 Then Wv := MediaDW Else Wv := MediaW;
    If (Nm = 'min-width') Or (Nm = 'min-device-width') Then Ok := Wv >= V
    Else If (Nm = 'max-width') Or (Nm = 'max-device-width') Then Ok := Wv <= V
    Else If Nm = 'orientation' Then Ok := Vl = 'landscape'
    Else If Nm = 'prefers-color-scheme' Then Ok := Vl <> 'dark'
    Else If (Nm = 'hover') Or (Nm = 'pointer') Then Ok := (Vl = 'hover') Or (Vl = 'fine') Or (Vl = '')
    Else If (Nm = 'min-height') Or (Nm = 'min-device-height') Then Ok := 600 >= V
    Else If (Nm = 'max-height') Or (Nm = 'max-device-height') Then Ok := 480 <= V;
  End;
  If Neg Then Ok := Not Ok;
  MediaOne := Ok;
End;

Function MediaOk(Q : String) : Boolean;
Var K : LongInt;
Begin
  MediaOk := True;
  Q := TrimS(Q);
  If Q = '' Then Exit;
  Repeat
    K := Pos(',', Q);
    If K = 0 Then K := Length(Q) + 1;
    If MediaOne(Copy(Q, 1, K - 1)) Then Exit;
    Q := Copy(Q, K + 1, 255);
  Until Q = '';
  MediaOk := False;
End;

{ proprietes ajoutees (boite, position, fond, bordures) ; faux : laisser
  la suite d'ApplyDecl traiter la declaration }
Function CssMore(Var St : TStyle; P, V, L : String) : Boolean;
Var A, B, K : LongInt; W : Array[0..3] Of String; N : LongInt;
Begin
  CssMore := True;
  If P = 'background' Then CssBackground(St, V, L, True)
  Else If P = 'background-image' Then
  Begin
    If L = 'none' Then St.BImg := -1
    Else
    Begin
      A := CssUrl(V);
      If A <> 0 Then St.BImg := A;
    End;
  End
  Else If P = 'background-repeat' Then
  Begin
    If L = 'repeat-x' Then St.BRep := 2
    Else If L = 'repeat-y' Then St.BRep := 3
    Else If L = 'no-repeat' Then St.BRep := 4
    Else St.BRep := 1;
  End
  Else If P = 'background-position' Then BgPos(St, L)
  Else If P = 'display' Then
  Begin
    If L = 'none' Then St.Display := 1
    Else If (L = 'table') Then
    Begin
      St.Display := 2; St.DKind := 2;
    End
    Else If (L = 'table-row') Or (L = 'table-row-group') Or (L = 'table-header-group') Or
            (L = 'table-footer-group') Then
    Begin
      St.Display := 2; St.DKind := 3;
    End
    Else If L = 'table-cell' Then
    Begin
      St.Display := 2; St.DKind := 4;
    End
    Else If (L = 'inline-block') Or (L = 'inline-flex') Or (L = 'inline-grid') Or (L = 'inline-table') Then
    Begin
      St.Display := 3; St.DKind := 5;
    End
    Else If L = 'inline' Then
    Begin
      St.Display := 3; St.DKind := 1;
    End
    Else If (L = 'block') Or (L = 'list-item') Or (L = 'flex') Or (L = 'grid') Or (L = 'flow-root') Then
    Begin
      St.Display := 2; St.DKind := 1;
    End;
  End
  Else If P = 'visibility' Then
  Begin
    If (L = 'hidden') Or (L = 'collapse') Then St.InvisK := 2 Else If L = 'visible' Then St.InvisK := 1;
  End
  Else If P = 'opacity' Then
  Begin
    { opacite nulle : invisible (la place reste prise) }
    B := 0;
    For K := 1 To Length(L) Do If L[K] In ['1'..'9'] Then B := 1;
    If B = 0 Then St.InvisK := 2 Else St.InvisK := 1;
  End
  Else If P = 'width' Then
  Begin
    If CssWidth(L, A, B) Then
    Begin
      St.HasW := 1; St.WPm := A; St.WPx := B;
      If (A = 0) And (B > 0) Then St.Width := B;
    End
    Else If L = 'auto' Then St.HasW := 2;
  End
  Else If P = 'max-width' Then
  Begin
    If CssWidth(L, A, B) Then
    Begin
      St.HasMaxW := 1; St.MaxPm := A; St.MaxPx := B;
    End;
  End
  Else If P = 'height' Then
  Begin
    If CssLenS(L, A) And (A >= 0) Then
    Begin
      St.HasH := 1; St.Height := A;
    End
    Else If L = 'auto' Then St.HasH := 2;
  End
  Else If P = 'min-height' Then
  Begin
    If CssLenS(L, A) And (A >= 0) Then St.MinH := A;
  End
  Else If P = 'position' Then
  Begin
    If L = 'static' Then St.PosK := 1
    Else If (L = 'relative') Or (L = 'sticky') Then St.PosK := 2
    Else If L = 'absolute' Then St.PosK := 3
    Else If L = 'fixed' Then St.PosK := 4;
  End
  Else If (P = 'top') Or (P = 'left') Or (P = 'right') Or (P = 'bottom') Then
  Begin
    If Not CssLenS(L, A) Then A := NOLEN;
    If P = 'top' Then St.PTop := A
    Else If P = 'left' Then St.PLeft := A
    Else If P = 'right' Then St.PRight := A
    Else St.PBot := A;
  End
  Else If P = 'float' Then
  Begin
    If L = 'left' Then St.FloatK := 2 Else If L = 'right' Then St.FloatK := 3 Else St.FloatK := 1;
  End
  Else If (P = 'overflow') Or (P = 'overflow-x') Or (P = 'overflow-y') Then
  Begin
    If L = 'visible' Then St.OverK := 1 Else St.OverK := 2;
  End
  Else If P = 'white-space' Then
  Begin
    If (L = 'nowrap') Or (L = 'pre') Then St.NoWrapK := 2 Else St.NoWrapK := 1;
  End
  Else If P = 'border' Then CssBorder(St, V, 4)
  Else If P = 'border-top' Then CssBorder(St, V, 0)
  Else If P = 'border-right' Then CssBorder(St, V, 1)
  Else If P = 'border-bottom' Then CssBorder(St, V, 2)
  Else If P = 'border-left' Then CssBorder(St, V, 3)
  Else If P = 'border-width' Then CssQuad(V, False, St.BW[0], St.BW[1], St.BW[2], St.BW[3])
  Else If P = 'border-color' Then CssQuad(V, True, St.BC[0], St.BC[1], St.BC[2], St.BC[3])
  Else If P = 'border-style' Then
  Begin
    If (L = 'none') Or (L = 'hidden') Then
      For K := 0 To 3 Do St.BW[K] := 0;
  End
  Else If (P = 'border-top-width') Or (P = 'border-right-width') Or (P = 'border-bottom-width') Or
          (P = 'border-left-width') Then
  Begin
    If L = 'thin' Then A := 1 Else If L = 'medium' Then A := 3 Else If L = 'thick' Then A := 5
    Else If Not CssLenS(L, A) Then A := -1;
    If A >= 0 Then
    Begin
      If P = 'border-top-width' Then St.BW[0] := A
      Else If P = 'border-right-width' Then St.BW[1] := A
      Else If P = 'border-bottom-width' Then St.BW[2] := A
      Else St.BW[3] := A;
    End;
  End
  Else If (P = 'border-top-color') Or (P = 'border-right-color') Or (P = 'border-bottom-color') Or
          (P = 'border-left-color') Then
  Begin
    A := ParseColor(L);
    If A >= 0 Then
    Begin
      If P = 'border-top-color' Then St.BC[0] := A
      Else If P = 'border-right-color' Then St.BC[1] := A
      Else If P = 'border-bottom-color' Then St.BC[2] := A
      Else St.BC[3] := A;
    End;
  End
  Else If P = 'margin' Then
  Begin
    { marges automatiques (centrage), puis la suite d'ApplyDecl }
    N := 0;
    For K := 0 To 3 Do
    Begin
      W[K] := CssWord(L, K);
      If W[K] <> '' Then N := K + 1;
    End;
    If ((N = 1) And (W[0] = 'auto')) Or (((N = 2) Or (N = 3)) And (W[1] = 'auto')) Then
    Begin
      St.AutoL := 2; St.AutoR := 2;
    End
    Else If N >= 1 Then
    Begin
      St.AutoL := 1; St.AutoR := 1;
      If (N = 4) And (W[1] = 'auto') Then St.AutoR := 2;
      If (N = 4) And (W[3] = 'auto') Then St.AutoL := 2;
    End;
    CssMore := False;
  End
  Else If (P = 'margin-left') And (L = 'auto') Then St.AutoL := 2
  Else If (P = 'margin-right') And (L = 'auto') Then St.AutoR := 2
  Else CssMore := False;
End;

{ une declaration "prop: valeur" appliquee a St }
Procedure ApplyDecl(Var St : TStyle; P, V : String);
Var L : String; C, K : LongInt;
Begin
  P := LowStr(TrimS(P));
  V := TrimS(V);
  K := Pos('!important', LowStr(V));
  If K > 0 Then V := TrimS(Copy(V, 1, K - 1));
  L := LowStr(V);
  If CssMore(St, P, V, L) Then Exit;
  If P = 'color' Then
  Begin
    C := ParseColor(L);
    If C >= 0 Then St.Color := C;
  End
  Else If (P = 'background-color') Or (P = 'background') Then
  Begin
    If (L = 'transparent') Or (L = 'none') Then St.Back := -2
    Else
    Begin
      { premier mot de couleur de "background" }
      C := ParseColor(L);
      If C < 0 Then
      Begin
        K := Pos(' ', L);
        If K > 0 Then C := ParseColor(Copy(L, 1, K - 1));
        If (C < 0) And (Pos('#', L) > 0) Then C := ParseColor(Copy(L, Pos('#', L), 7));
      End;
      If C >= 0 Then St.Back := C;
    End;
  End
  Else If P = 'display' Then
  Begin
    If L = 'none' Then St.Display := 1
    Else If (L = 'block') Or (L = 'list-item') Or (L = 'flex') Or (L = 'grid') Or (L = 'table') Then St.Display := 2
    Else If (L = 'inline') Or (L = 'inline-block') Or (L = 'inline-flex') Then St.Display := 3;
  End
  Else If P = 'visibility' Then
  Begin
    If L = 'hidden' Then St.Display := 1;
  End
  Else If P = 'text-align' Then
  Begin
    If L = 'center' Then St.Align := 2
    Else If L = 'right' Then St.Align := 3
    Else If (L = 'left') Or (L = 'justify') Then St.Align := 1;
  End
  Else If P = 'font-weight' Then
  Begin
    If (L = 'bold') Or (L = 'bolder') Or (SVal(L, 0) >= 600) Then St.Bold := 1
    Else If (L = 'normal') Or (L = 'lighter') Or ((SVal(L, 0) > 0) And (SVal(L, 0) < 600)) Then St.Bold := 2;
  End
  Else If P = 'font-style' Then
  Begin
    If (L = 'italic') Or (L = 'oblique') Then St.Italic := 1 Else If L = 'normal' Then St.Italic := 2;
  End
  Else If (P = 'text-decoration') Or (P = 'text-decoration-line') Then
  Begin
    If Pos('underline', L) > 0 Then St.Under := 1 Else If L = 'none' Then St.Under := 2;
  End
  Else If P = 'font-size' Then
  Begin
    C := CssSize(L);
    If C > 0 Then St.Size := C;
  End
  Else If P = 'font' Then
  Begin
    If Pos('bold', L) > 0 Then St.Bold := 1;
    If Pos('italic', L) > 0 Then St.Italic := 1;
  End
  Else If P = 'width' Then
  Begin
    If (Pos('px', L) > 0) And (SVal(L, 0) > 0) Then St.Width := SVal(L, 0);
  End
  Else If P = 'margin' Then CssBox(L, St.MarT, St.MarR, St.MarB, St.MarL)
  Else If P = 'padding' Then CssBox(L, St.PadT, St.PadR, St.PadB, St.PadL)
  Else If P = 'margin-top' Then St.MarT := CssLen(L)
  Else If P = 'margin-right' Then St.MarR := CssLen(L)
  Else If P = 'margin-bottom' Then St.MarB := CssLen(L)
  Else If P = 'margin-left' Then St.MarL := CssLen(L)
  Else If P = 'padding-top' Then St.PadT := CssLen(L)
  Else If P = 'padding-right' Then St.PadR := CssLen(L)
  Else If P = 'padding-bottom' Then St.PadB := CssLen(L)
  Else If P = 'padding-left' Then St.PadL := CssLen(L);
End;

Procedure StyleInit(Var St : TStyle);
Var K : LongInt;
Begin
  St.Color := -1; St.Back := -1; St.Display := 0; St.Align := 0;
  St.Bold := 0; St.Italic := 0; St.Under := 0; St.Size := 0; St.Width := 0;
  St.MarT := -1; St.MarR := -1; St.MarB := -1; St.MarL := -1;
  St.PadT := -1; St.PadR := -1; St.PadB := -1; St.PadL := -1;
  St.HasH := 0; St.HasW := 0; St.HasMaxW := 0; St.DKind := 0; St.PosK := 0; St.FloatK := 0;
  St.OverK := 0; St.InvisK := 0; St.NoWrapK := 0; St.AutoL := 0; St.AutoR := 0;
  St.Height := 0; St.MinH := 0; St.WPm := 0; St.WPx := 0; St.MaxPm := 0; St.MaxPx := 0;
  St.PTop := UNSET; St.PLeft := UNSET; St.PRight := UNSET; St.PBot := UNSET;
  St.BImg := 0; St.BImgI := 0; St.BPx := 0; St.BPy := 0; St.BRep := 0; St.HasBPos := 0;
  For K := 0 To 3 Do
  Begin
    St.BW[K] := -1; St.BC[K] := -1;
  End;
End;

{ declarations "a: b; c: d" lues dans l'arene (A, N) }
Procedure ApplyDecls(Var St : TStyle; A, N : LongInt);
Var I, C : LongInt; P, V : String; InVal : Boolean; Depth : LongInt;
Begin
  P := ''; V := ''; InVal := False; Depth := 0;
  For I := 0 To N Do
  Begin
    If I < N Then C := RdB(A + I) Else C := 59;
    If C = 40 Then Inc(Depth) Else If (C = 41) And (Depth > 0) Then Dec(Depth);
    If (C = 59) And (Depth = 0) Then
    Begin
      If InVal Then ApplyDecl(St, P, V);
      P := ''; V := ''; InVal := False;
    End
    Else If (C = 58) And Not InVal Then InVal := True
    Else If C >= 32 Then
    Begin
      If InVal Then
      Begin
        If Length(V) < 200 Then V := V + Chr(C);
      End
      Else If Length(P) < 40 Then P := P + Chr(C);
    End
    Else If InVal And (Length(V) < 200) Then V := V + ' ';
  End;
End;

{ selecteur compose "tag#id.cls.cls2" -> partie K de R ; faux si non pris
  en charge (attributs, pseudo-elements) }
Function ParseCompound(S : String; R : PRule; K : LongInt) : Boolean;
Var I : LongInt; Mode : Char; W : String;
Begin
  ParseCompound := False;
  R^.PTag[K] := ''; R^.PId[K] := ''; R^.PCls[K] := ''; R^.PCls2[K] := '';
  If S = '' Then Exit;
  If (Pos('[', S) > 0) Or (Pos('::', S) > 0) Then Exit;
  { pseudo-classes : seules :link et :visited (liens) sont gardees }
  I := Pos(':', S);
  If I > 0 Then
  Begin
    W := LowStr(Copy(S, I + 1, 20));
    If (W <> 'link') And (W <> 'visited') Then Exit;
    S := Copy(S, 1, I - 1);
    If S = '' Then S := 'a';
  End;
  Mode := 't'; W := '';
  For I := 1 To Length(S) + 1 Do
  Begin
    If (I > Length(S)) Or (S[I] = '#') Or (S[I] = '.') Then
    Begin
      If W <> '' Then
        Case Mode Of
          't' : If W <> '*' Then R^.PTag[K] := LowStr(Copy(W, 1, 15));
          '#' : R^.PId[K] := Copy(W, 1, 23);
          '.' : If R^.PCls[K] = '' Then R^.PCls[K] := Copy(W, 1, 23) Else R^.PCls2[K] := Copy(W, 1, 23);
        End;
      W := '';
      If I <= Length(S) Then Mode := S[I];
    End
    Else W := W + S[I];
  End;
  ParseCompound := True;
End;

{ un selecteur (sans virgule) et ses declarations }
Procedure AddRule(Sel : String; DA, DN : LongInt);
Var R : PRule; Parts : Array[0..3] Of String[63]; N, K, I : LongInt; W : String; Ok : Boolean;
Begin
  If NRules >= MAX_CSS Then Exit;
  Sel := TrimS(Sel);
  If Sel = '' Then Exit;
  { composes separes par des espaces ou ">" (traite comme descendant) }
  N := 0; W := '';
  For I := 1 To Length(Sel) + 1 Do
  Begin
    If (I > Length(Sel)) Or (Sel[I] = ' ') Or (Sel[I] = '>') Or (Sel[I] = '+') Or (Sel[I] = '~') Then
    Begin
      If W <> '' Then
      Begin
        If (Sel[MinI(I, Length(Sel))] = '+') Or (Sel[MinI(I, Length(Sel))] = '~') Then Exit;
        If N >= 4 Then Exit;
        Parts[N] := W;
        Inc(N);
      End;
      W := '';
    End
    Else W := W + Sel[I];
  End;
  If N = 0 Then Exit;
  R := Pointer(ArAlloc(SizeOf(TRule)));
  If R = Nil Then Exit;
  R^.NPart := N;
  R^.Spec := 0;
  Ok := True;
  For K := 0 To N - 1 Do
  Begin
    { partie 0 : la plus a droite }
    If Not ParseCompound(Parts[N - 1 - K], R, K) Then Ok := False;
    If R^.PId[K] <> '' Then R^.Spec := R^.Spec + 100;
    If R^.PCls[K] <> '' Then R^.Spec := R^.Spec + 10;
    If R^.PCls2[K] <> '' Then R^.Spec := R^.Spec + 10;
    If R^.PTag[K] <> '' Then R^.Spec := R^.Spec + 1;
  End;
  If Not Ok Then Exit;
  StyleInit(R^.St);
  ApplyDecls(R^.St, DA, DN);
  R^.Order := NRules;
  R^.Scope := CssScope;
  Rules[NRules] := R;
  Inc(NRules);
End;

{ feuille de style A..A+N-1 : regles "sel, sel (accolade) decl (accolade)", commentaires et
  @media (le contenu des @media screen/all est lu, les autres ignores) }
Procedure ParseCss(A, N : LongInt);
Var I, J, Lvl, B : LongInt; Sel, W : String; C : LongInt; Skip : Boolean;
Begin
  I := 0;
  While I < N Do
  Begin
    { commentaire }
    If (RdB(A + I) = 47) And (I + 1 < N) And (RdB(A + I + 1) = 42) Then
    Begin
      I := I + 2;
      While (I + 1 < N) And Not ((RdB(A + I) = 42) And (RdB(A + I + 1) = 47)) Do Inc(I);
      I := I + 2;
      Continue;
    End;
    { selecteur jusqu'a l'accolade ouvrante }
    Sel := '';
    While (I < N) And (RdB(A + I) <> 123) And (RdB(A + I) <> 125) Do
    Begin
      C := RdB(A + I);
      If (C = 47) And (I + 1 < N) And (RdB(A + I + 1) = 42) Then Break;
      { @charset, @import... : instruction terminee par un point-virgule }
      If (C = 59) And (Length(Sel) > 0) And (Sel[1] = '@') Then
      Begin
        Sel := '';
        Inc(I);
        Continue;
      End;
      If C < 32 Then C := 32;
      If (Length(Sel) < 250) And Not ((C = 32) And (Length(Sel) > 0) And (Sel[Length(Sel)] = ' ')) Then Sel := Sel + Chr(C);
      Inc(I);
    End;
    If I >= N Then Break;
    If (RdB(A + I) = 47) Then Continue;
    If RdB(A + I) = 125 Then
    Begin
      Inc(I);
      Continue;
    End;
    Inc(I);
    Sel := TrimS(Sel);
    If (Length(Sel) > 0) And (Sel[1] = '@') Then
    Begin
      W := LowStr(Sel);
      { @media : requete evaluee (largeur de la vue et de l'ecran) }
      Skip := Not ((Copy(W, 1, 6) = '@media') And MediaOk(Copy(W, 7, 255)));
      If Not Skip Then Continue;     { regles internes lues normalement }
      { bloc @ ignore (en entier, accolades imbriquees) }
      Lvl := 1;
      While (I < N) And (Lvl > 0) Do
      Begin
        If RdB(A + I) = 123 Then Inc(Lvl) Else If RdB(A + I) = 125 Then Dec(Lvl);
        Inc(I);
      End;
      Continue;
    End;
    { declarations jusqu'a l'accolade fermante }
    J := I;
    While (J < N) And (RdB(A + J) <> 125) Do Inc(J);
    B := 1;
    W := '';
    For B := 1 To Length(Sel) + 1 Do
    Begin
      If (B > Length(Sel)) Or (Sel[B] = ',') Then
      Begin
        AddRule(W, A + I, J - I);
        W := '';
      End
      Else W := W + Sel[B];
    End;
    I := J + 1;
  End;
End;

{ classes de l'element (liste separee par des espaces) : la classe C y
  est-elle ? }
Function HasClass(N : PNode; C : String) : Boolean;
Var A : PAttr; I, L, S, J : LongInt; Ok : Boolean;
Begin
  HasClass := False;
  A := FindAttr(N, 'class');
  If (A = Nil) Or (C = '') Then Exit;
  L := Length(C);
  I := 0;
  While I < A^.VLen Do
  Begin
    While (I < A^.VLen) And (RdB(A^.Val + I) <= 32) Do Inc(I);
    S := I;
    While (I < A^.VLen) And (RdB(A^.Val + I) > 32) Do Inc(I);
    If I - S = L Then
    Begin
      Ok := True;
      For J := 0 To L - 1 Do
        If Chr(RdB(A^.Val + S + J)) <> C[J + 1] Then Ok := False;
      If Ok Then
      Begin
        HasClass := True;
        Exit;
      End;
    End;
  End;
End;

Function MatchPart(N : PNode; R : PRule; K : LongInt) : Boolean;
Begin
  MatchPart := False;
  If (N = Nil) Or (N^.Kind <> NODE_ELEM) Then Exit;
  If (R^.PTag[K] <> '') And (R^.PTag[K] <> N^.Name) Then Exit;
  If (R^.PId[K] <> '') And (GetAttr(N, 'id') <> R^.PId[K]) Then Exit;
  If (R^.PCls[K] <> '') And Not HasClass(N, R^.PCls[K]) Then Exit;
  If (R^.PCls2[K] <> '') And Not HasClass(N, R^.PCls2[K]) Then Exit;
  MatchPart := True;
End;

Function MatchRule(N : PNode; R : PRule) : Boolean;
Var K : LongInt; P : PNode;
Begin
  MatchRule := False;
  If Not MatchPart(N, R, 0) Then Exit;
  P := N^.Parent;
  For K := 1 To R^.NPart - 1 Do
  Begin
    While (P <> Nil) And Not MatchPart(P, R, K) Do P := P^.Parent;
    If P = Nil Then Exit;
    P := P^.Parent;
  End;
  MatchRule := True;
End;

Procedure MergeStyle(Var D : TStyle; Var S : TStyle);
Begin
  If S.Color >= 0 Then D.Color := S.Color;
  If S.Back <> -1 Then D.Back := S.Back;
  If S.Display <> 0 Then D.Display := S.Display;
  If S.Align <> 0 Then D.Align := S.Align;
  If S.Bold <> 0 Then D.Bold := S.Bold;
  If S.Italic <> 0 Then D.Italic := S.Italic;
  If S.Under <> 0 Then D.Under := S.Under;
  If S.Size <> 0 Then D.Size := S.Size;
  If S.Width <> 0 Then D.Width := S.Width;
  If S.MarT >= 0 Then D.MarT := S.MarT;
  If S.MarR >= 0 Then D.MarR := S.MarR;
  If S.MarB >= 0 Then D.MarB := S.MarB;
  If S.MarL >= 0 Then D.MarL := S.MarL;
  If S.PadT >= 0 Then D.PadT := S.PadT;
  If S.PadR >= 0 Then D.PadR := S.PadR;
  If S.PadB >= 0 Then D.PadB := S.PadB;
  If S.PadL >= 0 Then D.PadL := S.PadL;
  If S.HasH <> 0 Then
  Begin
    D.HasH := S.HasH; D.Height := S.Height;
  End;
  If S.MinH > 0 Then D.MinH := S.MinH;
  If S.HasW <> 0 Then
  Begin
    D.HasW := S.HasW; D.WPm := S.WPm; D.WPx := S.WPx;
  End;
  If S.HasMaxW <> 0 Then
  Begin
    D.HasMaxW := S.HasMaxW; D.MaxPm := S.MaxPm; D.MaxPx := S.MaxPx;
  End;
  If S.DKind <> 0 Then D.DKind := S.DKind;
  If S.PosK <> 0 Then D.PosK := S.PosK;
  If S.FloatK <> 0 Then D.FloatK := S.FloatK;
  If S.OverK <> 0 Then D.OverK := S.OverK;
  If S.InvisK <> 0 Then D.InvisK := S.InvisK;
  If S.NoWrapK <> 0 Then D.NoWrapK := S.NoWrapK;
  If S.AutoL <> 0 Then D.AutoL := S.AutoL;
  If S.AutoR <> 0 Then D.AutoR := S.AutoR;
  If S.PTop <> UNSET Then D.PTop := S.PTop;
  If S.PLeft <> UNSET Then D.PLeft := S.PLeft;
  If S.PRight <> UNSET Then D.PRight := S.PRight;
  If S.PBot <> UNSET Then D.PBot := S.PBot;
  If S.BImg <> 0 Then D.BImg := S.BImg;
  If S.BRep <> 0 Then D.BRep := S.BRep;
  If S.HasBPos <> 0 Then
  Begin
    D.HasBPos := 1; D.BPx := S.BPx; D.BPy := S.BPy;
  End;
  If S.BW[0] >= 0 Then D.BW[0] := S.BW[0];
  If S.BW[1] >= 0 Then D.BW[1] := S.BW[1];
  If S.BW[2] >= 0 Then D.BW[2] := S.BW[2];
  If S.BW[3] >= 0 Then D.BW[3] := S.BW[3];
  If S.BC[0] >= 0 Then D.BC[0] := S.BC[0];
  If S.BC[1] >= 0 Then D.BC[1] := S.BC[1];
  If S.BC[2] >= 0 Then D.BC[2] := S.BC[2];
  If S.BC[3] >= 0 Then D.BC[3] := S.BC[3];
End;

{ style calcule d'un element (garde dans le noeud) ; Nil : aucun }
Function NodeStyle(N : PNode) : PStyle;
Var St : TStyle; K, J, Best, BestI : LongInt; Any : Boolean; A : PAttr; P : PStyle;
    Hit : Array[0..63] Of LongInt; NHit : LongInt; Anc : PNode;
Begin
  NodeStyle := Nil;
  If (N = Nil) Or (N^.Kind <> NODE_ELEM) Then Exit;
  If N^.Css = 1 Then Exit;
  If N^.Css > 1 Then
  Begin
    NodeStyle := Pointer(N^.Css);
    Exit;
  End;
  StyleInit(St);
  Any := False;
  { regles qui s'appliquent, par specificite puis ordre }
  NHit := 0;
  { les feuilles d'un cadre ne valent que pour lui, celles de la page
    pas pour ses cadres }
  Anc := IframeOf(N);
  For K := 0 To NRules - 1 Do
    If (NHit < 64) And (Rules[K]^.Scope = Anc) And MatchRule(N, Rules[K]) Then
    Begin
      Hit[NHit] := K;
      Inc(NHit);
    End;
  For J := 1 To NHit Do
  Begin
    Best := 2147483647; BestI := -1;
    For K := 0 To NHit - 1 Do
      If Hit[K] >= 0 Then
      Begin
        If BestI < 0 Then
        Begin
          Best := Rules[Hit[K]]^.Spec; BestI := K;
        End
        Else If Rules[Hit[K]]^.Spec < Best Then
        Begin
          Best := Rules[Hit[K]]^.Spec; BestI := K;
        End
        Else If (Rules[Hit[K]]^.Spec = Best) And (Rules[Hit[K]]^.Order < Rules[Hit[BestI]]^.Order) Then
        Begin
          Best := Rules[Hit[K]]^.Spec; BestI := K;
        End;
      End;
    If BestI < 0 Then Break;
    MergeStyle(St, Rules[Hit[BestI]]^.St);
    Hit[BestI] := -1;
    Any := True;
  End;
  A := FindAttr(N, 'style');
  If A <> Nil Then
  Begin
    CssBase := BaseUrl;
    ApplyDecls(St, A^.Val, A^.VLen);
    Any := True;
  End;
  If Not Any Then
  Begin
    N^.Css := 1;
    Exit;
  End;
  P := Pointer(ArAlloc(SizeOf(TStyle)));
  If P = Nil Then
  Begin
    N^.Css := 1;
    Exit;
  End;
  P^ := St;
  N^.Css := LongInt(P);
  NodeStyle := P;
End;

{ toutes les feuilles <style> du document }
Procedure CollectStyles(N : PNode);
Var C, S : PNode;
Begin
  If (N = Nil) Or StackLow Then Exit;
  C := N^.First;
  While C <> Nil Do
  Begin
    If (C^.Kind = NODE_ELEM) And (C^.Tag = TAG_STYLE) Then
    Begin
      If (C^.First <> Nil) And (C^.First^.Kind = NODE_TEXT) And
         ((GetAttr(C, 'media') = '') Or (Pos('screen', LowStr(GetAttr(C, 'media'))) > 0) Or
          (Pos('all', LowStr(GetAttr(C, 'media'))) > 0)) Then
      Begin
        If CssScope <> Nil Then CssBase := ResolveUrl(BaseUrl, GetAttr(CssScope, 'src')) Else CssBase := BaseUrl;
        ParseCss(C^.First^.Txt, C^.First^.TLen);
      End;
    End
    Else If (C^.Kind = NODE_ELEM) And (C^.Tag = TAG_LINK) Then
    Begin
      { feuille externe chargee par le navigateur (attribut interne #css) }
      If (FindAttr(C, '#css') <> Nil) And
         ((GetAttr(C, 'media') = '') Or (Pos('screen', LowStr(GetAttr(C, 'media'))) > 0) Or
          (Pos('all', LowStr(GetAttr(C, 'media'))) > 0)) Then
      Begin
        CssBase := ResolveUrl(BaseUrl, GetAttr(C, 'href'));
        ParseCss(FindAttr(C, '#css')^.Val, FindAttr(C, '#css')^.VLen);
      End;
    End
    Else If (C^.Kind = NODE_ELEM) And (C^.Tag = TAG_IFRAME) Then
    Begin
      { feuilles du document du cadre : pour lui seul }
      S := CssScope;
      CssScope := C;
      CollectStyles(C);
      CssScope := S;
    End
    Else If C^.Kind = NODE_ELEM Then CollectStyles(C);
    C := C^.Next;
  End;
End;

{ ==================================================================== }
{ Formulaires et images de la page (registres gardes entre deux mises  }
{ en page)                                                             }
{ ==================================================================== }

Var
  NForms : LongInt;
  FmNode : Array[0..MAX_FORMS - 1] Of PNode;
  NCtls : LongInt;
  CtType, CtForm, CtSel, CtImg : Array[0..MAX_CTRLS - 1] Of LongInt;
  CtNode : Array[0..MAX_CTRLS - 1] Of PNode;
  CtChk : Array[0..MAX_CTRLS - 1] Of Boolean;
  CtVal : Array[0..MAX_CTRLS - 1] Of String;
  CtX, CtY, CtW, CtH : Array[0..MAX_CTRLS - 1] Of LongInt;
  FocusCtl : LongInt;
  NImgs : LongInt;
  ImUrl, ImState, ImW, ImH, ImBits, ImBmi : Array[0..MAX_IMGS - 1] Of LongInt;
  ImMask : Array[0..MAX_IMGS - 1] Of LongInt;   { masque de transparence (DIB, blanc : transparent) ou 0 }
  ImgNext : LongInt;
  LoadImages : Boolean;
  PageBg, PageFg, LinkFg : LongInt;

Function CtlTypeOf(N : PNode) : LongInt;
Var T : String;
Begin
  CtlTypeOf := 0;
  Case N^.Tag Of
    TAG_SELECT : CtlTypeOf := CT_SELECT;
    TAG_TEXTAREA : CtlTypeOf := CT_TEXTAREA;
    TAG_BUTTON :
      Begin
        T := LowStr(GetAttr(N, 'type'));
        If T = 'reset' Then CtlTypeOf := CT_RESET
        Else If T = 'button' Then CtlTypeOf := CT_BUTTON
        Else CtlTypeOf := CT_SUBMIT;
      End;
    TAG_INPUT :
      Begin
        T := LowStr(GetAttr(N, 'type'));
        If (T = '') Or (T = 'text') Or (T = 'search') Or (T = 'email') Or (T = 'url') Or (T = 'tel') Or
           (T = 'number') Or (T = 'date') Then CtlTypeOf := CT_TEXT
        Else If T = 'password' Then CtlTypeOf := CT_PASSWORD
        Else If T = 'submit' Then CtlTypeOf := CT_SUBMIT
        Else If T = 'checkbox' Then CtlTypeOf := CT_CHECK
        Else If T = 'radio' Then CtlTypeOf := CT_RADIO
        Else If T = 'hidden' Then CtlTypeOf := CT_HIDDEN
        Else If T = 'button' Then CtlTypeOf := CT_BUTTON
        Else If T = 'reset' Then CtlTypeOf := CT_RESET
        Else If T = 'image' Then CtlTypeOf := CT_IMAGE
        Else If T = 'file' Then CtlTypeOf := CT_BUTTON
        Else CtlTypeOf := CT_TEXT;
      End;
  End;
End;

Function AddImage(Src : String) : LongInt;
Var K : LongInt; U : String;
Begin
  AddImage := -1;
  Src := TrimS(Src);
  If (Src = '') Or StartsWith(Src, 'data:') Or StartsWith(Src, 'javascript:') Then Exit;
  U := ResolveUrl(BaseUrl, Src);
  { meme image deja demandee }
  For K := 0 To NImgs - 1 Do
    If ArGet(ImUrl[K], RdB(ImUrl[K] - 1)) = U Then
    Begin
      AddImage := K;
      Exit;
    End;
  If NImgs >= MAX_IMGS Then Exit;
  K := ArAlloc(Length(U) + 2);
  If K = 0 Then Exit;
  WrB(K, Length(U));
  MemCopy(LongInt(@U[1]), K + 1, Length(U));
  ImUrl[NImgs] := K + 1;
  ImState[NImgs] := 0; ImW[NImgs] := 0; ImH[NImgs] := 0; ImBits[NImgs] := 0; ImBmi[NImgs] := 0;
  ImMask[NImgs] := 0;
  AddImage := NImgs;
  Inc(NImgs);
End;

Function ImgUrlOf(I : LongInt) : String;
Begin
  ImgUrlOf := ArGet(ImUrl[I], RdB(ImUrl[I] - 1));
End;

{ premier passage sur l'arbre : formulaires, controles, images, couleurs
  du corps du document }
Procedure ScanDoc(N : PNode; Form : LongInt);
Var C : PNode; T, K : LongInt; S : String;
Begin
  If (N = Nil) Or StackLow Then Exit;
  C := N^.First;
  While C <> Nil Do
  Begin
    If C^.Kind = NODE_ELEM Then
    Begin
      Case C^.Tag Of
        TAG_FORM :
          If NForms < MAX_FORMS Then
          Begin
            FmNode[NForms] := C;
            Inc(NForms);
            ScanDoc(C, NForms - 1);
            C := C^.Next;
            Continue;
          End;
        TAG_BODY :
          Begin
            S := GetAttr(C, 'bgcolor');
            If ParseColor(S) >= 0 Then PageBg := ParseColor(S);
            S := GetAttr(C, 'text');
            If ParseColor(S) >= 0 Then PageFg := ParseColor(S);
            S := GetAttr(C, 'link');
            If ParseColor(S) >= 0 Then LinkFg := ParseColor(S);
          End;
        TAG_IMG :
          C^.Aux := AddImage(GetAttr(C, 'src')) + 1;
      End;
      T := CtlTypeOf(C);
      If (T <> 0) And (NCtls < MAX_CTRLS) Then
      Begin
        K := NCtls;
        Inc(NCtls);
        C^.Aux := K + 1;
        CtType[K] := T; CtNode[K] := C; CtForm[K] := Form; CtChk[K] := HasAttr(C, 'checked');
        CtSel[K] := 0; CtImg[K] := -1;
        If T = CT_TEXTAREA Then CtVal[K] := NodeText(C)
        Else CtVal[K] := GetAttr(C, 'value');
        If T = CT_IMAGE Then CtImg[K] := AddImage(GetAttr(C, 'src'));
      End;
      If (C^.Tag <> TAG_SELECT) And (C^.Tag <> TAG_TEXTAREA) Then ScanDoc(C, Form);
    End;
    C := C^.Next;
  End;
End;

{ options d'une liste deroulante : nombre, texte et valeur de la Ieme }
Function OptCount(Sel : PNode) : LongInt;
Var C, G : PNode; N : LongInt;
Begin
  N := 0;
  C := Sel^.First;
  While C <> Nil Do
  Begin
    If (C^.Kind = NODE_ELEM) And (C^.Tag = TAG_OPTION) Then Inc(N)
    Else If (C^.Kind = NODE_ELEM) And (C^.Tag = TAG_OPTGROUP) Then
    Begin
      G := C^.First;
      While G <> Nil Do
      Begin
        If (G^.Kind = NODE_ELEM) And (G^.Tag = TAG_OPTION) Then Inc(N);
        G := G^.Next;
      End;
    End;
    C := C^.Next;
  End;
  OptCount := N;
End;

Function OptNode(Sel : PNode; I : LongInt) : PNode;
Var C, G : PNode; N : LongInt;
Begin
  OptNode := Nil;
  N := 0;
  C := Sel^.First;
  While C <> Nil Do
  Begin
    If (C^.Kind = NODE_ELEM) And (C^.Tag = TAG_OPTION) Then
    Begin
      If N = I Then
      Begin
        OptNode := C;
        Exit;
      End;
      Inc(N);
    End
    Else If (C^.Kind = NODE_ELEM) And (C^.Tag = TAG_OPTGROUP) Then
    Begin
      G := C^.First;
      While G <> Nil Do
      Begin
        If (G^.Kind = NODE_ELEM) And (G^.Tag = TAG_OPTION) Then
        Begin
          If N = I Then
          Begin
            OptNode := G;
            Exit;
          End;
          Inc(N);
        End;
        G := G^.Next;
      End;
    End;
    C := C^.Next;
  End;
End;

Function OptText(Sel : PNode; I : LongInt) : String;
Begin
  OptText := TrimS(NodeText(OptNode(Sel, I)));
End;

Function OptValue(Sel : PNode; I : LongInt) : String;
Var O : PNode;
Begin
  O := OptNode(Sel, I);
  If O = Nil Then OptValue := ''
  Else If HasAttr(O, 'value') Then OptValue := GetAttr(O, 'value')
  Else OptValue := TrimS(NodeText(O));
End;

Procedure InitSelects;
Var K, I : LongInt;
Begin
  For K := 0 To NCtls - 1 Do
    If CtType[K] = CT_SELECT Then
    Begin
      CtSel[K] := 0;
      For I := 0 To OptCount(CtNode[K]) - 1 Do
        If HasAttr(OptNode(CtNode[K], I), 'selected') Then CtSel[K] := I;
    End;
End;

Function IsHiddenTag(T : LongInt) : Boolean; Forward;

{ images de fond des feuilles de style (chargees avec celles de la page) }
Procedure ScanBg(N : PNode);
Var C : PNode; Cs : PStyle; K : LongInt;
Begin
  If (N = Nil) Or StackLow Then Exit;
  C := N^.First;
  While C <> Nil Do
  Begin
    If C^.Kind = NODE_ELEM Then
    Begin
      Cs := NodeStyle(C);
      If (Cs <> Nil) And (Cs^.BImg > 0) And (Cs^.BImgI = 0) And (Cs^.Display <> 1) Then
      Begin
        K := AddImage(ArGet(Cs^.BImg + 1, RdB(Cs^.BImg)));
        Cs^.BImgI := K + 1;
      End;
      If Not IsHiddenTag(C^.Tag) Then ScanBg(C);
    End;
    C := C^.Next;
  End;
End;

{ ==================================================================== }
{ Mise en page : liste d'affichage dans une arene propre, refaite a     }
{ chaque changement de largeur ou d'image                               }
{ ==================================================================== }

Type
  TSt = Record
    Color, Back, Link : LongInt;
    Scale, Flags, Align, Pre, NoWrap : Byte;
  End;

Const
  CharWs : Array[1..3] Of LongInt = (8, 12, 16);
  CharHs : Array[1..3] Of LongInt = (16, 24, 32);
  MAX_LINE = 400;

Var
  LaBase, LaUsed, LaSize : LongInt;
  OpFirst, OpLast : POp;
  CurElem : PNode;                { element en cours de mise en page }
  LX0, LX1, CurY, CurAlign, VGap : LongInt;
  LnN, LnW : LongInt;
  LnOp : Array[0..MAX_LINE - 1] Of POp;
  PendSpace : Boolean;
  InvisN : LongInt;               { > 0 : operations invisibles (opacity: 0, visibility: hidden) }
  PageH, PageW, LayGen : LongInt;
  MLine, MMin, MMax : LongInt;
  NAnch : LongInt;
  AnchName : Array[0..199] Of String[31];
  AnchY : Array[0..199] Of LongInt;
  ViewSource : Boolean;
  PlainText : Boolean;            { document text/plain (noir, pas de couleurs de source) }

Procedure LaInit;
Begin
  LaSize := 4194304;
  LaBase := MemAlloc(LaSize);
  If LaBase = 0 Then
  Begin
    LaSize := 1048576;
    LaBase := MemAlloc(LaSize);
  End;
  LaUsed := 0;
End;

Function LaAlloc(N : LongInt) : LongInt;
Begin
  LaAlloc := 0;
  N := (N + 3) And Not 3;
  If (LaBase = 0) Or (LaUsed + N > LaSize) Then Exit;
  LaAlloc := LaBase + LaUsed;
  MemFill(LaBase + LaUsed, N, 0);
  LaUsed := LaUsed + N;
End;

Function LaStr(S : String) : LongInt;
Var A, K : LongInt;
Begin
  A := LaAlloc(Length(S) + 1);
  If A <> 0 Then
    For K := 1 To Length(S) Do WrB(A + K - 1, Ord(S[K]));
  LaStr := A;
End;

Function NewOp(Kind : LongInt) : POp;
Var O : POp;
Begin
  O := Pointer(LaAlloc(SizeOf(TOp)));
  If O <> Nil Then
  Begin
    O^.Kind := Kind;
    If InvisN > 0 Then O^.Kind := 0;
    O^.Elem := CurElem;
    If OpLast = Nil Then OpFirst := O Else OpLast^.Next := O;
    OpLast := O;
  End;
  NewOp := O;
End;

{ rectangle plein (fond) ; la hauteur peut etre corrigee plus tard }
Function RectOp(X, Y, W, H, C : LongInt) : POp;
Var O : POp;
Begin
  O := NewOp(OP_RECT);
  If O <> Nil Then
  Begin
    O^.X := X; O^.Y := Y; O^.W := W; O^.H := H; O^.Color := C;
  End;
  RectOp := O;
End;

Function FrameOp(X, Y, W, H, C : LongInt) : POp;
Var O : POp;
Begin
  O := NewOp(OP_FRAME);
  If O <> Nil Then
  Begin
    O^.X := X; O^.Y := Y; O^.W := W; O^.H := H; O^.Color := C;
  End;
  FrameOp := O;
End;

Procedure ShiftOps(After, Last : POp; Dy : LongInt);
Var O : POp;
Begin
  If (Dy = 0) Or (Last = Nil) Then Exit;
  If After = Nil Then O := OpFirst Else O := After^.Next;
  While O <> Nil Do
  Begin
    O^.Y := O^.Y + Dy;
    If O = Last Then Exit;
    O := O^.Next;
  End;
End;

Procedure ShiftOpsXY(After, Last : POp; Dx, Dy : LongInt);
Var O : POp;
Begin
  If ((Dx = 0) And (Dy = 0)) Or (Last = Nil) Or (Last = After) Then Exit;
  If After = Nil Then O := OpFirst Else O := After^.Next;
  While O <> Nil Do
  Begin
    O^.X := O^.X + Dx; O^.Y := O^.Y + Dy;
    If O = Last Then Exit;
    O := O^.Next;
  End;
End;

{ espace vertical (les marges consecutives se confondent) }
Procedure VSpace(M : LongInt);
Begin
  If M > VGap Then
  Begin
    CurY := CurY + M - VGap;
    VGap := M;
  End;
End;

{ fin de la ligne courante : hauteur, alignement, position verticale }
Procedure FlushLine;
Var K, H, Dx, Ox, Oy : LongInt;
Begin
  If LnN = 0 Then
  Begin
    LnW := 0;
    Exit;
  End;
  H := 0;
  For K := 0 To LnN - 1 Do
    If LnOp[K]^.H > H Then H := LnOp[K]^.H;
  Dx := 0;
  If CurAlign = 2 Then Dx := MaxI(0, (LX1 - LX0 - LnW) Div 2)
  Else If CurAlign = 3 Then Dx := MaxI(0, LX1 - LX0 - LnW);
  For K := 0 To LnN - 1 Do
  Begin
    Ox := LnOp[K]^.X; Oy := LnOp[K]^.Y;
    LnOp[K]^.X := LnOp[K]^.X + Dx;
    LnOp[K]^.Y := CurY + H - LnOp[K]^.H;
    { inline-block : son contenu suit }
    If LnOp[K]^.Kind = OP_GROUP Then
      ShiftOpsXY(LnOp[K], Pointer(LnOp[K]^.Data), LnOp[K]^.X - Ox, LnOp[K]^.Y - Oy);
  End;
  CurY := CurY + H + 2;
  VGap := 0;
  LnN := 0; LnW := 0;
  PendSpace := False;
End;

{ saut de ligne force (<br>) }
Procedure LineBreak(Var St : TSt);
Begin
  If LnN = 0 Then
  Begin
    CurY := CurY + CharHs[St.Scale] + 2;
    VGap := 0;
  End
  Else FlushLine;
End;

{ place un element de W x H pels sur la ligne (retour a la ligne si
  necessaire) ; rend sa position X }
Function PlaceItem(W : LongInt; Var St : TSt) : LongInt;
Var Sp : LongInt;
Begin
  If PendSpace And (LnN > 0) Then Sp := CharWs[St.Scale] Else Sp := 0;
  If (LnN > 0) And (St.NoWrap = 0) And (LnW + Sp + W > LX1 - LX0) Then
  Begin
    FlushLine;
    Sp := 0;
  End;
  PlaceItem := LX0 + LnW + Sp;
  LnW := LnW + Sp + W;
  PendSpace := False;
End;

Procedure PushLine(O : POp);
Begin
  If O = Nil Then Exit;
  If LnN >= MAX_LINE Then FlushLine;
  LnOp[LnN] := O;
  Inc(LnN);
End;

Procedure AddWord(A, N : LongInt; Var St : TSt);
Var O : POp; W, Cw, Fit, X : LongInt;
Begin
  Cw := CharWs[St.Scale];
  While N > 0 Do
  Begin
    W := N * Cw;
    { mot plus large que la ligne : coupe }
    Fit := N;
    If (W > LX1 - LX0) And (St.NoWrap = 0) Then
    Begin
      If LnN > 0 Then FlushLine;
      Fit := MaxI(1, (LX1 - LX0) Div Cw);
      If Fit > N Then Fit := N;
      W := Fit * Cw;
    End;
    X := PlaceItem(W, St);
    O := NewOp(OP_TEXT);
    If O = Nil Then Exit;
    O^.X := X; O^.W := W; O^.H := CharHs[St.Scale];
    O^.Data := A; O^.Len := Fit;
    O^.Color := St.Color; O^.Style := St.Flags; O^.Size := St.Scale; O^.Link := St.Link;
    PushLine(O);
    A := A + Fit; N := N - Fit;
  End;
End;

{ texte d'un noeud : mots, espaces regroupes (sauf <pre>) }
Procedure AddText(T : PNode; Var St : TSt);
Var I, J, N, C : LongInt;
Begin
  N := T^.TLen;
  I := 0;
  If St.Pre <> 0 Then
  Begin
    While I < N Do
    Begin
      J := I;
      While (J < N) And (RdB(T^.Txt + J) <> 10) And (RdB(T^.Txt + J) <> 13) Do Inc(J);
      If J > I Then AddWord(T^.Txt + I, J - I, St);
      If J < N Then
      Begin
        If RdB(T^.Txt + J) = 13 Then
        Begin
          If (J + 1 < N) And (RdB(T^.Txt + J + 1) = 10) Then Inc(J);
        End;
        LineBreak(St);
      End;
      I := J + 1;
    End;
    Exit;
  End;
  While I < N Do
  Begin
    C := RdB(T^.Txt + I);
    If (C = 32) Or (C = 9) Or (C = 10) Or (C = 13) Or (C = 12) Then
    Begin
      PendSpace := True;
      Inc(I);
    End
    Else
    Begin
      J := I;
      While J < N Do
      Begin
        C := RdB(T^.Txt + J);
        If (C = 32) Or (C = 9) Or (C = 10) Or (C = 13) Or (C = 12) Then Break;
        Inc(J);
      End;
      AddWord(T^.Txt + I, J - I, St);
      I := J;
    End;
  End;
End;

{ texte genere (puces, etiquettes) }
Procedure AddStr(S : String; Var St : TSt);
Var A : LongInt;
Begin
  If S = '' Then Exit;
  A := LaStr(S);
  If A <> 0 Then AddWord(A, Length(S), St);
End;

{ --- tailles des images et des controles --- }

Procedure AttrSize(N : PNode; Var W, H : LongInt);
Var S : String;
Begin
  W := 0; H := 0;
  S := GetAttr(N, 'width');
  If (S <> '') And (Pos('%', S) = 0) Then W := SVal(S, 0);
  S := GetAttr(N, 'height');
  If (S <> '') And (Pos('%', S) = 0) Then H := SVal(S, 0);
  If (W < 0) Or (W > 4000) Then W := 0;
  If (H < 0) Or (H > 4000) Then H := 0;
End;

Procedure ImgSize(N : PNode; I : LongInt; Var W, H : LongInt);
Var Aw, Ah : LongInt;
Begin
  AttrSize(N, Aw, Ah);
  W := Aw; H := Ah;
  If (I >= 0) And (ImState[I] = 1) And (ImW[I] > 0) And (ImH[I] > 0) Then
  Begin
    If (W = 0) And (H = 0) Then
    Begin
      W := ImW[I]; H := ImH[I];
    End
    Else If W = 0 Then W := (ImW[I] * H) Div ImH[I]
    Else If H = 0 Then H := (ImH[I] * W) Div ImW[I];
  End
  Else
  Begin
    If W = 0 Then
    Begin
      If GetAttr(N, 'alt') <> '' Then W := MinI(240, Length(GetAttr(N, 'alt')) * 8 + 8) Else W := 20;
    End;
    If H = 0 Then H := 20;
  End;
  If W < 1 Then W := 1;
  If H < 1 Then H := 1;
End;

Function CtlLabel(K : LongInt) : String;
Var S : String;
Begin
  S := CtVal[K];
  If CtNode[K]^.Tag = TAG_BUTTON Then S := TrimS(NodeText(CtNode[K]));
  If S = '' Then
    Case CtType[K] Of
      CT_SUBMIT : S := 'Envoyer';
      CT_RESET : S := 'Effacer';
      CT_IMAGE : S := GetAttr(CtNode[K], 'alt');
      CT_BUTTON : S := 'Bouton';
    End;
  If Length(S) > 40 Then S := Copy(S, 1, 40);
  CtlLabel := S;
End;

Procedure CtlSize(K : LongInt; Var W, H : LongInt);
Var N, I, L : LongInt; S : String;
Begin
  W := 0; H := 22;
  Case CtType[K] Of
    CT_TEXT, CT_PASSWORD :
      Begin
        N := SVal(GetAttr(CtNode[K], 'size'), 20);
        If (N < 2) Or (N > 80) Then N := 20;
        W := N * 8 + 8;
      End;
    CT_CHECK, CT_RADIO :
      Begin
        W := 14; H := 14;
      End;
    CT_SELECT :
      Begin
        L := 4;
        For I := 0 To MinI(OptCount(CtNode[K]), 60) - 1 Do
        Begin
          S := OptText(CtNode[K], I);
          If Length(S) > L Then L := Length(S);
        End;
        W := MinI(40, L) * 8 + 28;
      End;
    CT_TEXTAREA :
      Begin
        N := SVal(GetAttr(CtNode[K], 'cols'), 40);
        If (N < 4) Or (N > 100) Then N := 40;
        W := N * 8 + 8;
        N := SVal(GetAttr(CtNode[K], 'rows'), 3);
        If (N < 1) Or (N > 30) Then N := 3;
        H := N * 16 + 6;
      End;
    CT_IMAGE :
      If (CtImg[K] >= 0) Then ImgSize(CtNode[K], CtImg[K], W, H)
      Else W := Length(CtlLabel(K)) * 8 + 16;
    CT_HIDDEN : W := 0;
  Else
    W := Length(CtlLabel(K)) * 8 + 20;
  End;
End;

{ --- styles des elements --- }

Function IsBlockTag(T : LongInt) : Boolean;
Begin
  IsBlockTag := (T = TAG_P) Or (T = TAG_DIV) Or ((T >= TAG_H1) And (T <= TAG_H6)) Or (T = TAG_UL) Or
                (T = TAG_OL) Or (T = TAG_LI) Or (T = TAG_DL) Or (T = TAG_DT) Or (T = TAG_DD) Or (T = TAG_TABLE) Or
                (T = TAG_FORM) Or (T = TAG_HR) Or (T = TAG_PRE) Or (T = TAG_BLOCKQUOTE) Or (T = TAG_CENTER) Or
                (T = TAG_SECTION) Or (T = TAG_ARTICLE) Or (T = TAG_NAV) Or (T = TAG_ASIDE) Or (T = TAG_HEADER) Or
                (T = TAG_FOOTER) Or (T = TAG_MAIN) Or (T = TAG_ADDRESS) Or (T = TAG_FIELDSET) Or
                (T = TAG_LEGEND) Or (T = TAG_FIGURE) Or (T = TAG_FIGCAPTION) Or (T = TAG_DETAILS) Or
                (T = TAG_SUMMARY) Or (T = TAG_DIALOG) Or (T = TAG_MENU) Or (T = TAG_CAPTION) Or
                (T = TAG_BODY) Or (T = TAG_HTML) Or (T = TAG_NOSCRIPT) Or (T = TAG_TR) Or (T = TAG_TBODY) Or
                (T = TAG_THEAD) Or (T = TAG_TFOOT);
End;

Function IsHiddenTag(T : LongInt) : Boolean;
Begin
  IsHiddenTag := (T = TAG_HEAD) Or (T = TAG_SCRIPT) Or (T = TAG_STYLE) Or (T = TAG_TITLE) Or (T = TAG_TEMPLATE) Or
                 (T = TAG_META) Or (T = TAG_LINK) Or (T = TAG_BASE) Or (T = TAG_MAP) Or (T = TAG_AREA) Or
                 (T = TAG_OPTION) Or (T = TAG_OPTGROUP) Or (T = TAG_AUDIO) Or (T = TAG_VIDEO) Or
                 (T = TAG_CANVAS) Or (T = TAG_SVG) Or (T = TAG_EMBED) Or (T = TAG_OBJECT) Or (T = TAG_COLGROUP) Or
                 (T = TAG_COL) Or (T = TAG_DIALOG);
End;

Function FontScale(Size : LongInt) : LongInt;
Begin
  If Size >= 6 Then FontScale := 3
  Else If Size >= 5 Then FontScale := 2
  Else FontScale := 1;
End;

{ style herite + balise + attributs + CSS de N ; rend 0 : cache,
  1 : bloc, 2 : en ligne }
Function ApplyStyle(N : PNode; Var St : TSt) : LongInt;
Var D, Sz : LongInt; S : String; Cs : PStyle;
Begin
  If IsHiddenTag(N^.Tag) Or HasAttr(N, 'hidden') Then
  Begin
    ApplyStyle := 0;
    Exit;
  End;
  If IsBlockTag(N^.Tag) Then D := 1 Else D := 2;
  St.Back := -1;
  Case N^.Tag Of
    TAG_B, TAG_STRONG, TAG_TH, TAG_DT, TAG_SUMMARY, TAG_LEGEND : St.Flags := St.Flags Or ST_BOLD;
    TAG_I, TAG_EM, TAG_CITE, TAG_VAR, TAG_DFN, TAG_ADDRESS, TAG_Q : St.Flags := St.Flags Or ST_ITALIC;
    TAG_U, TAG_INS : St.Flags := St.Flags Or ST_UNDER;
    TAG_S, TAG_STRIKE, TAG_DEL : St.Flags := St.Flags Or ST_STRIKE;
    TAG_CODE, TAG_KBD, TAG_SAMP : St.Flags := St.Flags Or ST_MONO;
    TAG_PRE :
      Begin
        St.Pre := 1; St.Flags := St.Flags Or ST_MONO;
      End;
    TAG_H1 :
      Begin
        St.Scale := 3; St.Flags := St.Flags Or ST_BOLD;
      End;
    TAG_H2 :
      Begin
        St.Scale := 2; St.Flags := St.Flags Or ST_BOLD;
      End;
    TAG_H3, TAG_H4, TAG_H5, TAG_H6 :
      Begin
        St.Scale := 1; St.Flags := St.Flags Or ST_BOLD;
      End;
    TAG_BIG : If St.Scale < 3 Then Inc(St.Scale);
    TAG_CENTER : St.Align := 2;
    TAG_MARK : St.Back := $FFFF00;
    TAG_A :
      If HasAttr(N, 'href') Then
      Begin
        St.Link := LongInt(N);
        St.Color := LinkFg;
        St.Flags := St.Flags Or ST_UNDER;
      End;
    TAG_FONT :
      Begin
        S := GetAttr(N, 'color');
        If ParseColor(S) >= 0 Then St.Color := ParseColor(S);
        S := GetAttr(N, 'size');
        If S <> '' Then
        Begin
          If S[1] = '+' Then Sz := 3 + SVal(Copy(S, 2, 3), 0)
          Else If S[1] = '-' Then Sz := 3 - SVal(Copy(S, 2, 3), 0)
          Else Sz := SVal(S, 3);
          St.Scale := FontScale(Sz);
        End;
      End;
  End;
  { alignement (attribut align) }
  S := LowStr(GetAttr(N, 'align'));
  If (N^.Tag <> TAG_IMG) And (N^.Tag <> TAG_TABLE) Then
  Begin
    If S = 'center' Then St.Align := 2
    Else If S = 'right' Then St.Align := 3
    Else If S = 'left' Then St.Align := 1;
  End;
  S := GetAttr(N, 'bgcolor');
  If (S <> '') And (ParseColor(S) >= 0) Then St.Back := ParseColor(S);
  { feuilles de style }
  Cs := NodeStyle(N);
  If Cs <> Nil Then
  Begin
    If Cs^.Display = 1 Then
    Begin
      ApplyStyle := 0;
      Exit;
    End;
    If (Cs^.Display = 2) And (N^.Tag <> TAG_TD) And (N^.Tag <> TAG_TH) Then D := 1;
    If (Cs^.Display = 3) And (N^.Tag <> TAG_TABLE) And (N^.Tag <> TAG_TR) And ((N^.Tag <> TAG_LI) Or (Cs^.DKind <> 0)) Then
      D := 2;
    If Cs^.Color >= 0 Then St.Color := Cs^.Color;
    If Cs^.Back >= 0 Then St.Back := Cs^.Back;
    If Cs^.Align <> 0 Then St.Align := Cs^.Align;
    If Cs^.Bold = 1 Then St.Flags := St.Flags Or ST_BOLD Else If Cs^.Bold = 2 Then St.Flags := St.Flags And Not ST_BOLD;
    If Cs^.Italic = 1 Then St.Flags := St.Flags Or ST_ITALIC
    Else If Cs^.Italic = 2 Then St.Flags := St.Flags And Not ST_ITALIC;
    If Cs^.Under = 1 Then St.Flags := St.Flags Or ST_UNDER
    Else If Cs^.Under = 2 Then St.Flags := St.Flags And Not ST_UNDER;
    If Cs^.Size <> 0 Then St.Scale := FontScale(Cs^.Size);
  End;
  ApplyStyle := D;
End;

{ ==================================================================== }
{ Mesure des largeurs minimale et maximale (cellules de tableaux)       }
{ ==================================================================== }

{ marges et retraits CSS d'un element (0 si absents) }
Procedure CssEdges(C : PNode; Var T, R, B, L : LongInt; Var HasT, HasB : Boolean);
Var Cs : PStyle;
Begin
  T := 0; R := 0; B := 0; L := 0; HasT := False; HasB := False;
  Cs := NodeStyle(C);
  If Cs = Nil Then Exit;
  HasT := Cs^.MarT >= 0; HasB := Cs^.MarB >= 0;
  T := MaxI(0, Cs^.MarT) + MaxI(0, Cs^.PadT);
  B := MaxI(0, Cs^.MarB) + MaxI(0, Cs^.PadB);
  L := MaxI(0, Cs^.MarL) + MaxI(0, Cs^.PadL);
  R := MaxI(0, Cs^.MarR) + MaxI(0, Cs^.PadR);
End;

Procedure MeasureTable(T : PNode; Var St : TSt; Var Mn, Mx : LongInt); Forward;

Procedure MeasureFlow(N : PNode; Var St : TSt);
Var C : PNode; S2 : TSt; D, W, H, I, J, Cw, Len, SMin, SMax, SLine, Ind, K, ET, ER, EB, EL : LongInt;
    HasT, HasB : Boolean; Cs : PStyle;
Begin
  If StackLow Then Exit;
  C := N^.First;
  While C <> Nil Do
  Begin
    If C^.Kind = NODE_TEXT Then
    Begin
      Cw := CharWs[St.Scale];
      I := 0;
      While I < C^.TLen Do
      Begin
        J := I;
        While (J < C^.TLen) And (RdB(C^.Txt + J) > 32) Do Inc(J);
        If J > I Then
        Begin
          Len := (J - I) * Cw;
          If Len > MMin Then MMin := Len;
          MLine := MLine + Len;
        End;
        If J < C^.TLen Then
        Begin
          If (St.Pre <> 0) And (RdB(C^.Txt + J) = 10) Then
          Begin
            If MLine > MMax Then MMax := MLine;
            MLine := 0;
          End
          Else MLine := MLine + Cw;
        End;
        I := J + 1;
      End;
    End
    Else If C^.Kind = NODE_ELEM Then
    Begin
      S2 := St;
      D := ApplyStyle(C, S2);
      Cs := NodeStyle(C);
      { hors du flux : ne compte pas }
      If (D <> 0) And (Cs <> Nil) And ((Cs^.PosK = 3) Or (Cs^.PosK = 4)) Then D := 0;
      If (D <> 0) And (Cs <> Nil) And (Cs^.HasW = 1) And (Cs^.WPm = 0) And (C^.Tag <> TAG_TABLE) Then
      Begin
        { largeur CSS en pels : celle de la boite }
        W := Cs^.WPx + MaxI(0, Cs^.PadL) + MaxI(0, Cs^.PadR) + MaxI(0, Cs^.BW[1]) + MaxI(0, Cs^.BW[3]) +
             MaxI(0, Cs^.MarL) + MaxI(0, Cs^.MarR);
        If W > MMin Then MMin := W;
        If (D = 1) Or (Cs^.FloatK >= 2) Then
        Begin
          If MLine > MMax Then MMax := MLine;
          MLine := 0;
          If W > MMax Then MMax := W;
        End
        Else MLine := MLine + W;
        D := 0;
      End;
      If D <> 0 Then
      Begin
        If C^.Tag = TAG_BR Then
        Begin
          If MLine > MMax Then MMax := MLine;
          MLine := 0;
        End
        Else If C^.Tag = TAG_IMG Then
        Begin
          ImgSize(C, C^.Aux - 1, W, H);
          If W > MMin Then MMin := W;
          MLine := MLine + W;
        End
        Else If C^.Tag = TAG_IFRAME Then
        Begin
          { cadre : element remplace (largeur en pels, sinon souple) }
          W := 0;
          If Pos('%', GetAttr(C, 'width')) = 0 Then W := SVal(GetAttr(C, 'width'), 300);
          If W > MMin Then MMin := W;
          MLine := MLine + W;
        End
        Else If (C^.Aux > 0) And (C^.Tag <> TAG_IMG) Then
        Begin
          CtlSize(C^.Aux - 1, W, H);
          If W > MMin Then MMin := W;
          MLine := MLine + W + 4;
        End
        Else If C^.Tag = TAG_TABLE Then
        Begin
          MeasureTable(C, S2, W, H);
          If MLine > MMax Then MMax := MLine;
          MLine := 0;
          If W > MMin Then MMin := W;
          If H > MMax Then MMax := H;
        End
        Else If D = 1 Then
        Begin
          { bloc : mesure a part, retrait compris }
          If MLine > MMax Then MMax := MLine;
          SMin := MMin; SMax := MMax;
          MMin := 0; MMax := 0; MLine := 0;
          MeasureFlow(C, S2);
          If MLine > MMax Then MMax := MLine;
          Ind := 0;
          If (C^.Tag = TAG_UL) Or (C^.Tag = TAG_OL) Or (C^.Tag = TAG_DD) Then Ind := 32
          Else If C^.Tag = TAG_BLOCKQUOTE Then Ind := 64;
          CssEdges(C, ET, ER, EB, EL, HasT, HasB);
          Ind := Ind + EL + ER;
          K := MMin + Ind;
          MMin := MaxI(SMin, K);
          MMax := MaxI(SMax, MMax + Ind);
          MLine := 0;
        End
        Else
        Begin
          CssEdges(C, ET, ER, EB, EL, HasT, HasB);
          MLine := MLine + EL;
          MeasureFlow(C, S2);
          MLine := MLine + ER;
        End;
      End;
    End;
    C := C^.Next;
  End;
End;

{ largeurs d'une cellule }
Procedure MeasureCell(C : PNode; Var St : TSt; Var Mn, Mx : LongInt);
Var SL, SMn, SMx : LongInt;
Begin
  SL := MLine; SMn := MMin; SMx := MMax;
  MLine := 0; MMin := 0; MMax := 0;
  MeasureFlow(C, St);
  If MLine > MMax Then MMax := MLine;
  Mn := MMin; Mx := MMax;
  MLine := SL; MMin := SMn; MMax := SMx;
End;

{ ==================================================================== }
{ Tableaux                                                              }
{ ==================================================================== }

Type
  PCell = ^TCell;
  TCell = Record
    Node : PNode;
    Row, Col, Span, RSpan : LongInt;
    Mn, Mx : LongInt;
  End;
  PLongArr = ^TLongArr;
  TLongArr = Array[0..MAX_COLS] Of LongInt;

Var
  TabDepth : LongInt;

{ cellules d'un tableau (lignes de <table>, <thead>, <tbody>, <tfoot>) ;
  Cells : tableau de PCell dans l'arene de mise en page }
Function CollectCells(T : PNode; Var Cells : LongInt; Var NRow, NCol : LongInt) : LongInt;
Var Sec, R, C : PNode; N, Col, Sp, K, Rs, Cap : LongInt; P : PCell; Occ : Array[0..MAX_COLS] Of LongInt;
Begin
  Cap := 2000;
  Cells := LaAlloc(Cap * 4);
  N := 0; NRow := 0; NCol := 0;
  For K := 0 To MAX_COLS Do Occ[K] := 0;
  If Cells = 0 Then
  Begin
    CollectCells := 0;
    Exit;
  End;
  Sec := T^.First;
  While Sec <> Nil Do
  Begin
    If (Sec^.Kind = NODE_ELEM) And ((Sec^.Tag = TAG_TR) Or (Sec^.Tag = TAG_THEAD) Or (Sec^.Tag = TAG_TBODY) Or
                                    (Sec^.Tag = TAG_TFOOT)) Then
    Begin
      If Sec^.Tag = TAG_TR Then R := Sec Else R := Sec^.First;
      While R <> Nil Do
      Begin
        If (R^.Kind = NODE_ELEM) And (R^.Tag = TAG_TR) And (NRow < 1000) Then
        Begin
          Col := 0;
          C := R^.First;
          While C <> Nil Do
          Begin
            If (C^.Kind = NODE_ELEM) And ((C^.Tag = TAG_TD) Or (C^.Tag = TAG_TH)) And (N < Cap) Then
            Begin
              While (Col < MAX_COLS) And (Occ[Col] > 0) Do Inc(Col);
              If Col >= MAX_COLS Then Break;
              Sp := SVal(GetAttr(C, 'colspan'), 1);
              If Sp < 1 Then Sp := 1;
              If Col + Sp > MAX_COLS Then Sp := MAX_COLS - Col;
              Rs := SVal(GetAttr(C, 'rowspan'), 1);
              If (Rs < 1) Or (Rs > 100) Then Rs := 1;
              P := Pointer(LaAlloc(SizeOf(TCell)));
              If P = Nil Then Break;
              P^.Node := C; P^.Row := NRow; P^.Col := Col; P^.Span := Sp; P^.RSpan := Rs;
              WrL(Cells + N * 4, LongInt(P));
              Inc(N);
              For K := Col To Col + Sp - 1 Do
                If Rs > 1 Then Occ[K] := Rs;
              Col := Col + Sp;
              If Col > NCol Then NCol := Col;
            End;
            C := C^.Next;
          End;
          Inc(NRow);
          For K := 0 To MAX_COLS - 1 Do
            If Occ[K] > 0 Then Dec(Occ[K]);
        End;
        If Sec^.Tag = TAG_TR Then R := Nil Else R := R^.Next;
      End;
    End;
    Sec := Sec^.Next;
  End;
  CollectCells := N;
End;

Function CellAt(Cells, I : LongInt) : PCell;
Begin
  CellAt := Pointer(RdL(Cells + I * 4));
End;

{ largeurs des colonnes : minimum et maximum de chaque colonne }
Procedure ColWidths(Cells, N, NCol, Pad : LongInt; Var St : TSt; CMn, CMx, CFx : PLongArr);
Var I, K, Need, Have, Sp, W, Mn1, Mx1, Nf : LongInt; P : PCell; S2 : TSt; S : String;
Begin
  For K := 0 To NCol Do
  Begin
    CMn^[K] := 0; CMx^[K] := 0; CFx^[K] := 0;
  End;
  { cellules d'une colonne d'abord, puis cellules a plusieurs colonnes }
  For Sp := 1 To 2 Do
    For I := 0 To N - 1 Do
    Begin
      P := CellAt(Cells, I);
      If ((Sp = 1) And (P^.Span = 1)) Or ((Sp = 2) And (P^.Span > 1)) Then
      Begin
        If Sp = 1 Then
        Begin
          S2 := St;
          Mn1 := 0; Mx1 := 0;
          If ApplyStyle(P^.Node, S2) <> 0 Then MeasureCell(P^.Node, S2, Mn1, Mx1);
          P^.Mn := Mn1; P^.Mx := Mx1;
          P^.Mn := P^.Mn + 2 * Pad; P^.Mx := P^.Mx + 2 * Pad;
          S := GetAttr(P^.Node, 'width');
          If (S <> '') And (Pos('%', S) = 0) Then
          Begin
            W := SVal(S, 0);
            If (W > 0) And (W < 2000) Then
            Begin
              If W > CFx^[P^.Col] Then CFx^[P^.Col] := W;
              If W > P^.Mx Then P^.Mx := W;
            End;
          End;
          If P^.Mn > CMn^[P^.Col] Then CMn^[P^.Col] := P^.Mn;
          If P^.Mx > CMx^[P^.Col] Then CMx^[P^.Col] := P^.Mx;
        End
        Else
        Begin
          S2 := St;
          Mn1 := 0; Mx1 := 0;
          If ApplyStyle(P^.Node, S2) <> 0 Then MeasureCell(P^.Node, S2, Mn1, Mx1);
          P^.Mn := Mn1; P^.Mx := Mx1;
          P^.Mn := P^.Mn + 2 * Pad; P^.Mx := P^.Mx + 2 * Pad;
          { le surplus va aux colonnes sans largeur fixe (width="20") }
          Nf := 0;
          For K := P^.Col To P^.Col + P^.Span - 1 Do If CFx^[K] = 0 Then Inc(Nf);
          Have := 0;
          For K := P^.Col To P^.Col + P^.Span - 1 Do Have := Have + CMn^[K];
          If P^.Mn > Have Then
          Begin
            If Nf > 0 Then Need := (P^.Mn - Have + Nf - 1) Div Nf Else Need := (P^.Mn - Have + P^.Span - 1) Div P^.Span;
            For K := P^.Col To P^.Col + P^.Span - 1 Do
              If (Nf = 0) Or (CFx^[K] = 0) Then CMn^[K] := CMn^[K] + Need;
          End;
          Have := 0;
          For K := P^.Col To P^.Col + P^.Span - 1 Do Have := Have + CMx^[K];
          If P^.Mx > Have Then
          Begin
            If Nf > 0 Then Need := (P^.Mx - Have + Nf - 1) Div Nf Else Need := (P^.Mx - Have + P^.Span - 1) Div P^.Span;
            For K := P^.Col To P^.Col + P^.Span - 1 Do
              If (Nf = 0) Or (CFx^[K] = 0) Then CMx^[K] := CMx^[K] + Need;
          End;
        End;
      End;
    End;
  For K := 0 To NCol - 1 Do
    If CMx^[K] < CMn^[K] Then CMx^[K] := CMn^[K];
End;

Procedure TableAttrs(T : PNode; Var Border, Pad, Spc : LongInt);
Var S : String;
Begin
  Border := 0;
  If HasAttr(T, 'border') Then
  Begin
    S := GetAttr(T, 'border');
    If S = '' Then Border := 1 Else Border := MinI(8, MaxI(0, SVal(S, 1)));
  End;
  Pad := MinI(30, MaxI(0, SVal(GetAttr(T, 'cellpadding'), 1)));
  Spc := MinI(30, MaxI(0, SVal(GetAttr(T, 'cellspacing'), 2)));
End;

Procedure MeasureTable(T : PNode; Var St : TSt; Var Mn, Mx : LongInt);
Var Cells, N, NRow, NCol, K, Border, Pad, Spc, Save : LongInt; CMn, CMx, CFx : PLongArr; S : String;
Begin
  If T^.MGen = LayGen Then
  Begin
    Mn := T^.MinW; Mx := T^.MaxW;
    Exit;
  End;
  Mn := 0; Mx := 0;
  If TabDepth > 12 Then
  Begin
    { trop profond : DoTable rendra le contenu en flot, on le mesure ainsi }
    MeasureCell(T, St, Mn, Mx);
    Exit;
  End;
  Inc(TabDepth);
  Save := LaUsed;
  TableAttrs(T, Border, Pad, Spc);
  N := CollectCells(T, Cells, NRow, NCol);
  CMn := Pointer(LaAlloc(SizeOf(TLongArr)));
  CMx := Pointer(LaAlloc(SizeOf(TLongArr)));
  CFx := Pointer(LaAlloc(SizeOf(TLongArr)));
  If (N > 0) And (CFx <> Nil) Then
  Begin
    ColWidths(Cells, N, NCol, Pad, St, CMn, CMx, CFx);
    For K := 0 To NCol - 1 Do
    Begin
      Mn := Mn + CMn^[K] + Spc;
      Mx := Mx + MaxI(CMx^[K], CFx^[K]) + Spc;
    End;
  End;
  Mn := Mn + Spc + 2 * Border; Mx := Mx + Spc + 2 * Border;
  S := GetAttr(T, 'width');
  If (S <> '') And (Pos('%', S) = 0) And (SVal(S, 0) > Mn) And (SVal(S, 0) < 3000) Then
  Begin
    Mn := SVal(S, 0); Mx := MaxI(Mx, Mn);
  End;
  { l'arene de mise en page est rendue (mesure seulement) }
  LaUsed := Save;
  T^.MinW := Mn; T^.MaxW := Mx; T^.MGen := LayGen;
  Dec(TabDepth);
End;

Procedure FlowChildren(N : PNode; Var St : TSt); Forward;

Procedure DoTable(T : PNode; Var St : TSt);
Var Cells, N, NRow, NCol, K, I, R, Border, Pad, Spc, Avail, TW, SumMn, Extra, Room, Give, X, Y0, RowY, RowH,
    CellH, Cx, Cw, TX, SaveX0, SaveX1, SaveAlign, Dy, VAl, Wt, TotW : LongInt;
    CMn, CMx, CFx, CW_, CX_ : PLongArr; P : PCell; S2, SR : TSt; S : String;
    TblBg, CellBg, RowOp : POp; Mark, Last : POp; RowN : PNode;
    CHt : Array[0..MAX_COLS] Of LongInt; CMark, CLast, CBg : Array[0..MAX_COLS] Of POp;
    CNode : Array[0..MAX_COLS] Of PCell;
Begin
  FlushLine;
  If TabDepth > 12 Then
  Begin
    FlowChildren(T, St);
    Exit;
  End;
  Inc(TabDepth);
  TableAttrs(T, Border, Pad, Spc);
  N := CollectCells(T, Cells, NRow, NCol);
  CMn := Pointer(LaAlloc(SizeOf(TLongArr)));
  CMx := Pointer(LaAlloc(SizeOf(TLongArr)));
  CFx := Pointer(LaAlloc(SizeOf(TLongArr)));
  CW_ := Pointer(LaAlloc(SizeOf(TLongArr)));
  CX_ := Pointer(LaAlloc(SizeOf(TLongArr)));
  If (N = 0) Or (CX_ = Nil) Or (NCol = 0) Then
  Begin
    Dec(TabDepth);
    FlowChildren(T, St);
    Exit;
  End;
  ColWidths(Cells, N, NCol, Pad, St, CMn, CMx, CFx);
  { largeur du tableau }
  Avail := MaxI(40, LX1 - LX0);
  SumMn := Spc * (NCol + 1) + 2 * Border;
  TotW := SumMn;
  For K := 0 To NCol - 1 Do
  Begin
    SumMn := SumMn + CMn^[K];
    TotW := TotW + MaxI(CMx^[K], CFx^[K]);
  End;
  S := GetAttr(T, 'width');
  If S = '' Then
  Begin
    If NodeStyle(T) <> Nil Then
      If NodeStyle(T)^.Width > 0 Then S := IStr(NodeStyle(T)^.Width);
  End;
  If (S <> '') And (Pos('%', S) > 0) Then TW := (Avail * MinI(100, MaxI(1, SVal(S, 100)))) Div 100
  Else If (S <> '') And (SVal(S, 0) > 0) Then TW := MinI(SVal(S, 0), MaxI(Avail, SumMn))
  Else TW := MinI(Avail, TotW);
  If TW < SumMn Then TW := SumMn;
  { colonnes : minimum, puis largeurs fixes, puis vers le maximum, puis
    le reste au prorata }
  For K := 0 To NCol - 1 Do CW_^[K] := CMn^[K];
  Extra := TW - SumMn;
  For K := 0 To NCol - 1 Do
    If (Extra > 0) And (CFx^[K] > CW_^[K]) Then
    Begin
      Give := MinI(Extra, CFx^[K] - CW_^[K]);
      CW_^[K] := CW_^[K] + Give;
      Extra := Extra - Give;
    End;
  If Extra > 0 Then
  Begin
    Room := 0;
    For K := 0 To NCol - 1 Do
      If CMx^[K] > CW_^[K] Then Room := Room + CMx^[K] - CW_^[K];
    If Room > 0 Then
    Begin
      Give := MinI(Extra, Room);
      Wt := 0;
      For K := 0 To NCol - 1 Do
        If CMx^[K] > CW_^[K] Then
        Begin
          I := (Give * (CMx^[K] - CW_^[K])) Div Room;
          CW_^[K] := CW_^[K] + I;
          Wt := Wt + I;
        End;
      Extra := Extra - Wt;
    End;
  End;
  If Extra > 0 Then
  Begin
    Wt := 0;
    For K := 0 To NCol - 1 Do
      If CFx^[K] = 0 Then Wt := Wt + MaxI(1, CW_^[K]);
    If Wt = 0 Then
      For K := 0 To NCol - 1 Do Wt := Wt + MaxI(1, CW_^[K]);
    Give := Extra;
    For K := 0 To NCol - 1 Do
      If (CFx^[K] = 0) Or (Wt = 0) Then
      Begin
        I := (Give * MaxI(1, CW_^[K])) Div MaxI(1, Wt);
        CW_^[K] := CW_^[K] + I;
        Extra := Extra - I;
      End;
    If Extra > 0 Then CW_^[NCol - 1] := CW_^[NCol - 1] + Extra;
  End;
  { position }
  S := LowStr(GetAttr(T, 'align'));
  TX := LX0;
  If (S = 'center') Or ((S = '') And (St.Align = 2)) Then TX := LX0 + MaxI(0, (Avail - TW) Div 2)
  Else If S = 'right' Then TX := LX0 + MaxI(0, Avail - TW);
  X := TX + Border + Spc;
  For K := 0 To NCol - 1 Do
  Begin
    CX_^[K] := X;
    X := X + CW_^[K] + Spc;
  End;
  SaveX0 := LX0; SaveX1 := LX1; SaveAlign := CurAlign;
  VSpace(2);
  Y0 := CurY;
  { fond du tableau }
  S2 := St;
  TblBg := Nil;
  S := GetAttr(T, 'bgcolor');
  If ParseColor(S) >= 0 Then TblBg := RectOp(TX, Y0, TW, 0, ParseColor(S))
  Else If NodeStyle(T) <> Nil Then
    If NodeStyle(T)^.Back >= 0 Then TblBg := RectOp(TX, Y0, TW, 0, NodeStyle(T)^.Back);
  { titre <caption> }
  RowN := T^.First;
  While RowN <> Nil Do
  Begin
    If (RowN^.Kind = NODE_ELEM) And (RowN^.Tag = TAG_CAPTION) Then
    Begin
      LX0 := TX; LX1 := TX + TW; CurAlign := 2;
      SR := St;
      If ApplyStyle(RowN, SR) <> 0 Then
      Begin
        FlowChildren(RowN, SR);
        FlushLine;
      End;
    End;
    RowN := RowN^.Next;
  End;
  CurY := CurY + Border + Spc;
  { lignes }
  I := 0;
  For R := 0 To NRow - 1 Do
  Begin
    RowY := CurY; RowH := 0;
    { attributs de la ligne }
    SR := St;
    RowOp := Nil;
    If (I < N) And (CellAt(Cells, I)^.Row = R) Then
    Begin
      RowN := CellAt(Cells, I)^.Node^.Parent;
      If ApplyStyle(RowN, SR) = 0 Then
      Begin
        { ligne cachee : sauter ses cellules }
        While (I < N) And (CellAt(Cells, I)^.Row = R) Do Inc(I);
        Continue;
      End;
      If SR.Back >= 0 Then RowOp := RectOp(TX + Border, RowY, TW - 2 * Border, 0, SR.Back);
    End;
    K := 0;
    While (I < N) And (CellAt(Cells, I)^.Row = R) Do
    Begin
      P := CellAt(Cells, I);
      Inc(I);
      If K > MAX_COLS Then Continue;
      S2 := SR;
      If P^.Node^.Tag = TAG_TH Then S2.Align := 2;
      If ApplyStyle(P^.Node, S2) = 0 Then Continue;
      Cx := CX_^[P^.Col];
      Cw := CX_^[P^.Col + P^.Span - 1] + CW_^[P^.Col + P^.Span - 1] - Cx;
      CellBg := Nil;
      If S2.Back >= 0 Then CellBg := RectOp(Cx, RowY, Cw, 0, S2.Back);
      Mark := OpLast;
      LX0 := Cx + Pad; LX1 := MaxI(LX0 + 8, Cx + Cw - Pad);
      CurAlign := S2.Align;
      CurY := RowY + Pad; VGap := Pad;
      PendSpace := False;
      FlowChildren(P^.Node, S2);
      FlushLine;
      CellH := CurY - RowY + Pad;
      If (P^.RSpan = 1) And (CellH > RowH) Then RowH := CellH;
      If P^.RSpan > 1 Then
        If CellH Div P^.RSpan > RowH Then RowH := CellH Div P^.RSpan;
      CHt[K] := CellH; CMark[K] := Mark; CLast[K] := OpLast; CBg[K] := CellBg; CNode[K] := P;
      Inc(K);
    End;
    If RowH < 2 * Pad + 4 Then RowH := MinI(2 * Pad + 4, 8);
    { alignement vertical, fonds et bordures des cellules }
    For Wt := 0 To K - 1 Do
    Begin
      P := CNode[Wt];
      S := LowStr(GetAttr(P^.Node, 'valign'));
      If S = '' Then S := LowStr(GetAttr(P^.Node^.Parent, 'valign'));
      Dy := 0;
      If (S = '') Or (S = 'middle') Or (S = 'center') Then Dy := (RowH - CHt[Wt]) Div 2
      Else If S = 'bottom' Then Dy := RowH - CHt[Wt];
      If (Dy > 0) And (CLast[Wt] <> CMark[Wt]) Then ShiftOps(CMark[Wt], CLast[Wt], Dy);
      If CBg[Wt] <> Nil Then CBg[Wt]^.H := RowH;
      If Border > 0 Then
      Begin
        Cx := CX_^[P^.Col];
        Cw := CX_^[P^.Col + P^.Span - 1] + CW_^[P^.Col + P^.Span - 1] - Cx;
        Dummy := LongInt(FrameOp(Cx, RowY, Cw, RowH, $808080));
      End;
    End;
    If RowOp <> Nil Then RowOp^.H := RowH;
    CurY := RowY + RowH + Spc;
  End;
  CurY := CurY + Border;
  If TblBg <> Nil Then TblBg^.H := CurY - Y0;
  If Border > 0 Then
  Begin
    Dummy := LongInt(FrameOp(TX, Y0, TW, CurY - Y0, $404040));
    If Border > 1 Then Dummy := LongInt(FrameOp(TX + 1, Y0 + 1, TW - 2, CurY - Y0 - 2, $C0C0C0));
  End;
  LX0 := SaveX0; LX1 := SaveX1; CurAlign := SaveAlign;
  VGap := 0;
  VSpace(2);
  PendSpace := False;
  If TX + TW > PageW Then PageW := TX + TW;
  Dec(TabDepth);
End;

{ ==================================================================== }
{ Elements                                                              }
{ ==================================================================== }

Var
  ListNum : Array[0..MAX_DEPTH] Of LongInt;
  ListKind : Array[0..MAX_DEPTH] Of LongInt;
  ListLvl : LongInt;

Procedure AddAnchor(N : PNode);
Var S : String;
Begin
  S := GetAttr(N, 'id');
  If (S = '') And (N^.Tag = TAG_A) Then S := GetAttr(N, 'name');
  If (S = '') Or (NAnch >= 200) Then Exit;
  AnchName[NAnch] := Copy(S, 1, 31);
  AnchY[NAnch] := CurY;
  Inc(NAnch);
End;

Procedure DoImage(N : PNode; Var St : TSt);
Var W, H, X, I : LongInt; O : POp; S : String;
Begin
  I := N^.Aux - 1;
  ImgSize(N, I, W, H);
  If W > LX1 - LX0 Then
  Begin
    H := (H * (LX1 - LX0)) Div W;
    W := LX1 - LX0;
    If H < 1 Then H := 1;
  End;
  X := PlaceItem(W, St);
  O := NewOp(OP_IMAGE);
  If O = Nil Then Exit;
  O^.X := X; O^.W := W; O^.H := H; O^.Data := I; O^.Link := St.Link;
  { texte de remplacement (image absente) }
  S := GetAttr(N, 'alt');
  If S <> '' Then
  Begin
    O^.Len := Length(S);
    O^.Back := LaStr(S);
  End;
  O^.Color := St.Color;
  PushLine(O);
  If (LowStr(GetAttr(N, 'align')) = 'right') Or (LowStr(GetAttr(N, 'align')) = 'left') Then PendSpace := True;
End;

Procedure DoControl(N : PNode; Var St : TSt);
Var K, W, H, X : LongInt; O : POp;
Begin
  K := N^.Aux - 1;
  If (K < 0) Or (K >= NCtls) Then Exit;
  If CtType[K] = CT_HIDDEN Then Exit;
  CtlSize(K, W, H);
  If W > LX1 - LX0 Then W := MaxI(16, LX1 - LX0);
  X := PlaceItem(W + 4, St);
  O := NewOp(OP_CTRL);
  If O = Nil Then Exit;
  O^.X := X + 2; O^.W := W; O^.H := H + 2; O^.Data := K;
  PushLine(O);
  PendSpace := True;
End;

Procedure DoHr(N : PNode; Var St : TSt);
Var O : POp; W, X : LongInt; S : String;
Begin
  FlushLine;
  VSpace(8);
  W := LX1 - LX0;
  S := GetAttr(N, 'width');
  If (S <> '') And (Pos('%', S) > 0) Then W := (W * MinI(100, SVal(S, 100))) Div 100
  Else If SVal(S, 0) > 0 Then W := MinI(W, SVal(S, 0));
  X := LX0;
  If LowStr(GetAttr(N, 'align')) <> 'left' Then X := LX0 + (LX1 - LX0 - W) Div 2;
  O := NewOp(OP_LINE);
  If O <> Nil Then
  Begin
    O^.X := X; O^.Y := CurY; O^.W := W; O^.H := 2; O^.Color := $808080; O^.Back := $FFFFFF;
  End;
  CurY := CurY + 2;
  VGap := 0;
  VSpace(8);
End;

{ puce ou numero d'un element de liste }
Procedure DoBullet(Var St : TSt);
Var O : POp; S : String; K, N : LongInt;
Begin
  K := 0; N := 0;
  If ListLvl > 0 Then
  Begin
    K := ListKind[ListLvl]; N := ListNum[ListLvl];
    Inc(ListNum[ListLvl]);
  End;
  If K >= 1 Then
  Begin
    { liste numerotee : 1. a. A. }
    If K = 2 Then S := Chr(97 + (N - 1) Mod 26) + '.'
    Else If K = 3 Then S := Chr(65 + (N - 1) Mod 26) + '.'
    Else S := IStr(N) + '.';
    O := NewOp(OP_TEXT);
    If O = Nil Then Exit;
    O^.X := LX0 - Length(S) * 8 - 6; O^.Y := CurY; O^.W := Length(S) * 8; O^.H := 16;
    O^.Data := LaStr(S); O^.Len := Length(S); O^.Color := St.Color; O^.Size := 1;
  End
  Else
  Begin
    O := NewOp(OP_BULLET);
    If O = Nil Then Exit;
    O^.X := LX0 - 14; O^.Y := CurY + (CharHs[St.Scale] - 6) Div 2; O^.W := 6; O^.H := 6;
    O^.Color := St.Color; O^.Style := ((ListLvl - 1) Mod 3);
  End;
End;

Procedure DoElem2(C : PNode; Var St : TSt); Forward;

{ element : les operations qu'il produit lui sont rattachees }
Procedure DoElem(C : PNode; Var St : TSt);
Var Save : PNode;
Begin
  Save := CurElem;
  CurElem := C;
  DoElem2(C, St);
  CurElem := Save;
End;

{ --- boites CSS 2 : positionnement, rangees (float, table-cell),
  inline-block, fonds en image, bordures, decoupage --- }

Type
  TRowItems = Array[0..31] Of PNode;
  TLineSave = Record
    N, W, P : LongInt;
    Ps : Boolean;
  End;

Var
  CbX, CbY, CbW : LongInt;        { bloc conteneur des elements positionnes }
  ForceW : LongInt;               { largeur imposee a la boite suivante (-1) }
  LastBg, LastBgI : POp;          { fonds de la derniere boite (rangees) }

Function PctW(Pm, Px, Base : LongInt) : LongInt;
Begin
  PctW := (Pm * Base) Div 10000 + Px;
End;

Function ValidLen(V : LongInt) : Boolean;
Begin
  ValidLen := (V <> UNSET) And (V <> NOLEN);
End;

{ ligne en cours mise de cote (contenu positionne ou inline-block) }
Procedure LineSave(Var L : TLineSave);
Var K : LongInt;
Begin
  L.N := LnN; L.W := LnW; L.Ps := PendSpace; L.P := 0;
  If LnN > 0 Then
  Begin
    L.P := LaAlloc(LnN * 4);
    If L.P <> 0 Then
      For K := 0 To LnN - 1 Do WrL(L.P + K * 4, LongInt(LnOp[K]))
    Else FlushLine;
  End;
  LnN := 0; LnW := 0; PendSpace := False;
End;

Procedure LineRestore(Var L : TLineSave);
Var K : LongInt;
Begin
  LnN := 0;
  If L.P <> 0 Then
  Begin
    For K := 0 To L.N - 1 Do LnOp[K] := Pointer(RdL(L.P + K * 4));
    LnN := L.N;
  End;
  LnW := L.W; PendSpace := L.Ps;
End;

Function ClipOp(X, Y, W, H : LongInt) : POp;
Var O : POp;
Begin
  O := NewOp(OP_CLIP);
  If O <> Nil Then
  Begin
    O^.X := X; O^.Y := Y; O^.W := W; O^.H := H;
    O^.Kind := OP_CLIP;
  End;
  ClipOp := O;
End;

Procedure UnclipOp;
Var O : POp;
Begin
  O := NewOp(OP_UNCLIP);
  If O <> Nil Then O^.Kind := OP_UNCLIP;
End;

{ image de fond de la boite (hauteur corrigee a la fin de la boite) }
Function BgImgOp(Cs : PStyle; X, Y, W : LongInt) : POp;
Var O : POp; K : LongInt;
Begin
  BgImgOp := Nil;
  If Cs^.BImgI = 0 Then
  Begin
    K := AddImage(ArGet(Cs^.BImg + 1, RdB(Cs^.BImg)));
    Cs^.BImgI := K + 1;
  End;
  If Cs^.BImgI <= 0 Then Exit;
  O := NewOp(OP_BGIMG);
  If O = Nil Then Exit;
  O^.X := X; O^.Y := Y; O^.W := W; O^.H := 0; O^.Data := Cs^.BImgI - 1;
  O^.Style := Cs^.BRep;
  If Cs^.HasBPos <> 0 Then
  Begin
    O^.Color := Cs^.BPx; O^.Back := Cs^.BPy;
  End;
  BgImgOp := O;
End;

{ marges, bordures et retraits horizontaux (pour les largeurs) }
Function EdgeW(Cs : PStyle) : LongInt;
Begin
  EdgeW := 0;
  If Cs = Nil Then Exit;
  EdgeW := MaxI(0, Cs^.PadL) + MaxI(0, Cs^.PadR) + MaxI(0, Cs^.BW[1]) + MaxI(0, Cs^.BW[3]);
End;

Function MarW(Cs : PStyle) : LongInt;
Begin
  MarW := 0;
  If Cs = Nil Then Exit;
  MarW := MaxI(0, Cs^.MarL) + MaxI(0, Cs^.MarR);
End;

{ element de bloc : marges, bordures, retraits, largeur (px, %, calc,
  auto), hauteur, fond (couleur et image), decoupage (overflow),
  position relative ; ForceW >= 0 : largeur exterieure imposee }
Procedure LayBlock(C : PNode; Var S2 : TSt);
Var Cs : PStyle; SX0, SX1, SAl, Top, Bot, Ind, ExR, K, MT, MR, MB, ML, BT, BR, BB, BL, PT, PR, PB, PL,
    Avail, BoxW, BoxX, BoxY, H, Mn, Mx, SCbX, SCbY, SCbW, FW, Dx, Dy : LongInt;
    Bg, BgI, Cl, First, Ob : POp; S : String; Pos : Boolean;
Begin
  FlushLine;
  FW := ForceW; ForceW := -1;
  Cs := NodeStyle(C);
  { corps : marges CSS a la place des 8 pels par defaut }
  If (C^.Tag = TAG_BODY) And (Cs <> Nil) Then
  Begin
    If Cs^.MarL >= 0 Then LX0 := MaxI(0, LX0 - 8 + Cs^.MarL);
    If Cs^.MarR >= 0 Then LX1 := LX1 + 8 - Cs^.MarR;
    If (Cs^.MarT >= 0) And (CurY = 8) Then
    Begin
      CurY := Cs^.MarT; VGap := 0;
    End;
  End;
  SX0 := LX0; SX1 := LX1; SAl := CurAlign;
  Top := 0; Bot := 0; Ind := 0; ExR := 0;
  Case C^.Tag Of
    TAG_P : Top := 12;
    TAG_H1 : Top := 16;
    TAG_H2 : Top := 14;
    TAG_H3, TAG_H4, TAG_H5, TAG_H6 : Top := 12;
    TAG_UL, TAG_OL, TAG_MENU :
      Begin
        If ListLvl = 0 Then Top := 10;
        Ind := 32;
      End;
    TAG_DL : Top := 8;
    TAG_DD : Ind := 40;
    TAG_BLOCKQUOTE :
      Begin
        Top := 12; Ind := 40; ExR := 40;
      End;
    TAG_PRE : Top := 12;
    TAG_FORM : Top := 0;
    TAG_FIELDSET :
      Begin
        Top := 8; Ind := 8; ExR := 8;
      End;
    TAG_FIGURE :
      Begin
        Top := 12; Ind := 40; ExR := 40;
      End;
  End;
  Bot := Top;
  If C^.Tag = TAG_FORM Then Bot := 12;
  MT := Top; MB := Bot; ML := 0; MR := ExR;
  BT := 0; BR := 0; BB := 0; BL := 0; PT := 0; PR := 0; PB := 0; PL := Ind;
  If (Cs <> Nil) And (C^.Tag <> TAG_BODY) And (C^.Tag <> TAG_HTML) Then
  Begin
    If Cs^.MarT >= 0 Then MT := Cs^.MarT;
    If Cs^.MarB >= 0 Then MB := Cs^.MarB;
    If Cs^.MarL >= 0 Then ML := Cs^.MarL;
    If Cs^.MarR >= 0 Then MR := ExR + Cs^.MarR;
    If Cs^.PadT >= 0 Then PT := Cs^.PadT;
    If Cs^.PadB >= 0 Then PB := Cs^.PadB;
    If Cs^.PadR >= 0 Then PR := Cs^.PadR;
    If Cs^.PadL >= 0 Then PL := Cs^.PadL;
    BT := MaxI(0, Cs^.BW[0]); BR := MaxI(0, Cs^.BW[1]); BB := MaxI(0, Cs^.BW[2]); BL := MaxI(0, Cs^.BW[3]);
  End;
  Avail := SX1 - SX0;
  If FW >= 0 Then
  Begin
    BoxX := SX0 + ML; BoxW := FW - ML - MR;
  End
  Else If (Cs <> Nil) And (Cs^.HasW = 1) Then
  Begin
    BoxW := PctW(Cs^.WPm, Cs^.WPx, Avail) + PL + PR + BL + BR;
    If (Cs^.AutoL = 2) And (Cs^.AutoR = 2) Then BoxX := SX0 + (Avail - BoxW) Div 2
    Else If Cs^.AutoL = 2 Then BoxX := SX1 - MR - BoxW
    Else BoxX := SX0 + ML;
  End
  Else If (Cs <> Nil) And (Cs^.DKind = 2) Then
  Begin
    { display: table sans largeur : largeur du contenu }
    MeasureCell(C, S2, Mn, Mx);
    BoxW := MinI(Avail - ML - MR, Mx + PL + PR + BL + BR + 2);
    If (Cs^.AutoL = 2) And (Cs^.AutoR = 2) Then BoxX := SX0 + (Avail - BoxW) Div 2 Else BoxX := SX0 + ML;
  End
  Else
  Begin
    BoxX := SX0 + ML; BoxW := Avail - ML - MR;
  End;
  If BoxW < 1 Then BoxW := 1;
  VSpace(MT);
  BoxY := CurY;
  First := OpLast;
  Bg := Nil; BgI := Nil; Cl := Nil;
  If (S2.Back >= 0) And (C^.Tag <> TAG_BODY) And (C^.Tag <> TAG_HTML) Then
    Bg := RectOp(BoxX, BoxY, BoxW, 0, S2.Back);
  If (Cs <> Nil) And (Cs^.BImg > 0) And (C^.Tag <> TAG_BODY) And (C^.Tag <> TAG_HTML) Then
    BgI := BgImgOp(Cs, BoxX, BoxY, BoxW);
  If (Cs <> Nil) And (Cs^.OverK = 2) And (Cs^.HasH = 1) Then
    Cl := ClipOp(BoxX, BoxY, BoxW, Cs^.Height + PT + PB + BT + BB);
  Pos := (Cs <> Nil) And (Cs^.PosK >= 2);
  If Pos Then
  Begin
    SCbX := CbX; SCbY := CbY; SCbW := CbW;
    CbX := BoxX; CbY := BoxY; CbW := BoxW;
  End;
  CurY := BoxY + BT + PT;
  If BT + PT > 0 Then VGap := 0;
  LX0 := BoxX + BL + PL; LX1 := BoxX + BoxW - BR - PR;
  If LX1 < LX0 + 8 Then LX1 := LX0 + 8;
  CurAlign := S2.Align;
  K := CurY;
  If (C^.Tag = TAG_UL) Or (C^.Tag = TAG_OL) Or (C^.Tag = TAG_MENU) Then
  Begin
    If ListLvl < MAX_DEPTH Then
    Begin
      Inc(ListLvl);
      ListNum[ListLvl] := SVal(GetAttr(C, 'start'), 1);
      ListKind[ListLvl] := 0;
      If C^.Tag = TAG_OL Then
      Begin
        S := GetAttr(C, 'type');
        If S = 'a' Then ListKind[ListLvl] := 2
        Else If S = 'A' Then ListKind[ListLvl] := 3
        Else ListKind[ListLvl] := 1;
      End;
      FlowChildren(C, S2);
      Dec(ListLvl);
    End
    Else FlowChildren(C, S2);
  End
  Else If C^.Tag = TAG_LI Then
  Begin
    If ListLvl = 0 Then
    Begin
      LX0 := MinI(LX1 - 16, LX0 + 24);
      Inc(ListLvl); ListKind[ListLvl] := 0; ListNum[ListLvl] := 1;
      DoBullet(S2);
      FlowChildren(C, S2);
      Dec(ListLvl);
    End
    Else
    Begin
      DoBullet(S2);
      FlowChildren(C, S2);
    End;
  End
  Else FlowChildren(C, S2);
  FlushLine;
  If (C^.Tag = TAG_LI) And (CurY = K) Then CurY := CurY + CharHs[S2.Scale] + 2;
  H := CurY + PB + BB - BoxY;
  If (Cs <> Nil) And (Cs^.HasH = 1) Then H := Cs^.Height + PT + PB + BT + BB;
  If (Cs <> Nil) And (Cs^.MinH > 0) And (H < Cs^.MinH + PT + PB + BT + BB) Then H := Cs^.MinH + PT + PB + BT + BB;
  CurY := BoxY + H;
  If PB + BB > 0 Then VGap := 0;
  If Bg <> Nil Then Bg^.H := H;
  If BgI <> Nil Then BgI^.H := H;
  If Cl <> Nil Then UnclipOp;
  If Cs <> Nil Then
  Begin
    If BT > 0 Then Ob := RectOp(BoxX, BoxY, BoxW, BT, MaxI(0, Cs^.BC[0]));
    If BB > 0 Then Ob := RectOp(BoxX, BoxY + H - BB, BoxW, BB, MaxI(0, Cs^.BC[2]));
    If BL > 0 Then Ob := RectOp(BoxX, BoxY, BL, H, MaxI(0, Cs^.BC[3]));
    If BR > 0 Then Ob := RectOp(BoxX + BoxW - BR, BoxY, BR, H, MaxI(0, Cs^.BC[1]));
  End;
  LastBg := Bg; LastBgI := BgI;
  If Pos Then
  Begin
    If Cs^.PosK = 2 Then
    Begin
      Dx := 0; Dy := 0;
      If ValidLen(Cs^.PLeft) Then Dx := Cs^.PLeft Else If ValidLen(Cs^.PRight) Then Dx := -Cs^.PRight;
      If ValidLen(Cs^.PTop) Then Dy := Cs^.PTop Else If ValidLen(Cs^.PBot) Then Dy := -Cs^.PBot;
      ShiftOpsXY(First, OpLast, Dx, Dy);
    End;
    CbX := SCbX; CbY := SCbY; CbW := SCbW;
  End;
  VSpace(MB);
  LX0 := SX0; LX1 := SX1; CurAlign := SAl;
End;

{ element positionne (absolute, fixed) : hors du flux, place dans son
  bloc conteneur ; largeur donnee, entre left et right, ou du contenu }
Procedure LayAbs(C : PNode; Var S2 : TSt; Cs : PStyle);
Var L : TLineSave; SCurY, SVGap, SX0, SX1, SAl, X, Y, W, Mn, Mx, CX, CY, CWd : LongInt;
Begin
  If StackLow Then Exit;
  LineSave(L);
  SCurY := CurY; SVGap := VGap; SX0 := LX0; SX1 := LX1; SAl := CurAlign;
  If Cs^.PosK = 4 Then
  Begin
    CX := 0; CY := 0; CWd := PageW;
  End
  Else
  Begin
    CX := CbX; CY := CbY; CWd := CbW;
  End;
  If Cs^.HasW = 1 Then W := PctW(Cs^.WPm, Cs^.WPx, CWd) + EdgeW(Cs)
  Else If ValidLen(Cs^.PLeft) And ValidLen(Cs^.PRight) Then W := CWd - Cs^.PLeft - Cs^.PRight - MarW(Cs)
  Else
  Begin
    MeasureCell(C, S2, Mn, Mx);
    W := MinI(Mx + EdgeW(Cs) + 1, MaxI(8, CWd));
  End;
  If W < 1 Then W := 1;
  W := W + MarW(Cs);
  If ValidLen(Cs^.PLeft) Then X := CX + Cs^.PLeft
  Else If ValidLen(Cs^.PRight) Then X := CX + CWd - Cs^.PRight - W
  Else X := LX0;
  If ValidLen(Cs^.PTop) Then Y := CY + Cs^.PTop Else Y := CurY;
  LX0 := X; LX1 := X + W; CurY := Y; VGap := 0;
  ForceW := W;
  LayBlock(C, S2);
  ForceW := -1;
  CurY := SCurY; VGap := SVGap; LX0 := SX0; LX1 := SX1; CurAlign := SAl;
  LineRestore(L);
End;

{ inline-block : boite placee sur la ligne comme un mot ; son contenu
  suit la ligne (operation OP_GROUP) quand celle-ci est alignee }
Procedure LayInlineBlock(C : PNode; Var S2 : TSt; Cs : PStyle);
Var L : TLineSave; G : POp; SCurY, SVGap, SX0, SX1, SAl, W, Mn, Mx, X, Avail : LongInt;
Begin
  If StackLow Then Exit;
  Avail := MaxI(8, LX1 - LX0);
  If Cs^.HasW = 1 Then W := PctW(Cs^.WPm, Cs^.WPx, Avail) + EdgeW(Cs)
  Else
  Begin
    MeasureCell(C, S2, Mn, Mx);
    W := MinI(Mx + EdgeW(Cs) + 1, Avail);
  End;
  W := MaxI(1, W + MarW(Cs));
  X := PlaceItem(W, S2);
  LineSave(L);
  SCurY := CurY; SVGap := VGap; SX0 := LX0; SX1 := LX1; SAl := CurAlign;
  G := NewOp(OP_GROUP);
  If G = Nil Then
  Begin
    LineRestore(L);
    Exit;
  End;
  G^.Kind := OP_GROUP;
  G^.X := X; G^.Y := CurY; G^.W := W;
  LX0 := X; LX1 := X + W; VGap := 0;
  ForceW := W;
  LayBlock(C, S2);
  ForceW := -1;
  G^.H := MaxI(1, CurY - G^.Y);
  G^.Data := LongInt(OpLast);
  CurY := SCurY; VGap := SVGap; LX0 := SX0; LX1 := SX1; CurAlign := SAl;
  LineRestore(L);
  PushLine(G);
End;

{ element d'une rangee : flottant, cellule (display: table-cell) ou
  enfant d'une rangee (display: table-row) }
Function RowItem(C : PNode; RowPar : Boolean) : Boolean;
Var Cs : PStyle;
Begin
  RowItem := False;
  If (C = Nil) Or (C^.Kind <> NODE_ELEM) Then Exit;
  If IsHiddenTag(C^.Tag) Or (C^.Tag = TAG_BR) Or (C^.Tag = TAG_SCRIPT) Or (C^.Tag = TAG_STYLE) Then Exit;
  Cs := NodeStyle(C);
  If (Cs <> Nil) And ((Cs^.Display = 1) Or (Cs^.PosK = 3) Or (Cs^.PosK = 4)) Then Exit;
  If RowPar Then
  Begin
    RowItem := True;
    Exit;
  End;
  If Cs = Nil Then Exit;
  RowItem := (Cs^.FloatK >= 2) Or (Cs^.DKind = 4);
End;

{ texte blanc ou commentaire entre deux elements d'une rangee }
Function BlankNode(C : PNode) : Boolean;
Var K : LongInt;
Begin
  BlankNode := True;
  If C^.Kind = NODE_COMMENT Then Exit;
  If (C^.Kind = NODE_ELEM) And ((C^.Tag = TAG_SCRIPT) Or (C^.Tag = TAG_STYLE)) Then Exit;
  BlankNode := False;
  If C^.Kind <> NODE_TEXT Then Exit;
  For K := 0 To C^.TLen - 1 Do
    If RdB(C^.Txt + K) > 32 Then Exit;
  BlankNode := True;
End;

{ rangee : boites cote a cote (largeurs donnees ou du contenu, flottants
  a droite depuis le bord droit, retour a la ligne si besoin) }
Procedure LayRow(Var It : TRowItems; N : LongInt; Var St : TSt; RowPar : Boolean);
Var K, D, Avail, Rem, TotMx, XL, XR, Y0, MaxB, W, X, SX0, SX1 : LongInt; Cs : PStyle; S2 : TSt;
    Wd, Mn, Mx, Ys : Array[0..31] Of LongInt; Fix, Cell : Array[0..31] Of Boolean; Bgs, BgIs : Array[0..31] Of POp;
Begin
  FlushLine;
  SX0 := LX0; SX1 := LX1; Avail := MaxI(8, SX1 - SX0);
  Rem := Avail; TotMx := 0;
  For K := 0 To N - 1 Do
  Begin
    Cs := NodeStyle(It[K]);
    S2 := St;
    D := ApplyStyle(It[K], S2);
    Cell[K] := RowPar Or ((Cs <> Nil) And (Cs^.DKind = 4) And (Cs^.FloatK < 2));
    Mn[K] := 0; Mx[K] := 0;
    If (Cs <> Nil) And (Cs^.HasW = 1) Then
    Begin
      Wd[K] := PctW(Cs^.WPm, Cs^.WPx, Avail) + EdgeW(Cs) + MarW(Cs);
      Fix[K] := True;
      Rem := Rem - Wd[K];
    End
    Else
    Begin
      MeasureCell(It[K], S2, Mn[K], Mx[K]);
      Mx[K] := Mx[K] + EdgeW(Cs) + MarW(Cs) + 1;
      Mn[K] := Mn[K] + EdgeW(Cs) + MarW(Cs);
      Fix[K] := False;
      TotMx := TotMx + Mx[K];
    End;
  End;
  For K := 0 To N - 1 Do
    If Not Fix[K] Then
    Begin
      If (TotMx > Rem) And (TotMx > 0) Then Wd[K] := MaxI(Mn[K], (Mx[K] * MaxI(0, Rem)) Div TotMx)
      Else If Cell[K] And (TotMx > 0) Then Wd[K] := Mx[K] + ((Rem - TotMx) * Mx[K]) Div TotMx
      Else Wd[K] := Mx[K];
    End;
  Y0 := CurY;
  XL := SX0; XR := SX1; MaxB := Y0;
  For K := 0 To N - 1 Do
  Begin
    W := MaxI(1, MinI(Wd[K], Avail));
    Cs := NodeStyle(It[K]);
    If (Cs <> Nil) And (Cs^.FloatK = 3) Then
    Begin
      If (XR - W < XL) And (XL > SX0) Then
      Begin
        Y0 := MaxB; XL := SX0; XR := SX1;
      End;
      XR := XR - W; X := XR;
    End
    Else
    Begin
      If (XL + W > XR) And (XL > SX0) Then
      Begin
        Y0 := MaxB; XL := SX0; XR := SX1;
      End;
      X := XL; XL := XL + W;
    End;
    LX0 := X; LX1 := X + W; CurY := Y0; VGap := 0;
    ForceW := W;
    LastBg := Nil; LastBgI := Nil;
    DoElem(It[K], St);
    ForceW := -1;
    FlushLine;
    Bgs[K] := LastBg; BgIs[K] := LastBgI; Ys[K] := Y0;
    If CurY > MaxB Then MaxB := CurY;
  End;
  { cellules : fonds a la hauteur de la rangee }
  For K := 0 To N - 1 Do
    If Cell[K] Then
    Begin
      If (Bgs[K] <> Nil) And (Bgs[K]^.Y >= Ys[K]) Then Bgs[K]^.H := MaxI(Bgs[K]^.H, MaxB - Bgs[K]^.Y);
      If (BgIs[K] <> Nil) And (BgIs[K]^.Y >= Ys[K]) Then BgIs[K]^.H := MaxI(BgIs[K]^.H, MaxB - BgIs[K]^.Y);
    End;
  CurY := MaxB; VGap := 0;
  LX0 := SX0; LX1 := SX1;
End;

{ corps (body) d'un sous-document ; le document lui-meme sinon }
Function FindBody(D : PNode) : PNode;
Var C, G : PNode;
Begin
  FindBody := D;
  C := D^.First;
  While C <> Nil Do
  Begin
    If (C^.Kind = NODE_ELEM) And (C^.Tag = TAG_BODY) Then
    Begin
      FindBody := C;
      Exit;
    End;
    If (C^.Kind = NODE_ELEM) And (C^.Tag = TAG_HTML) Then
    Begin
      G := C^.First;
      While G <> Nil Do
      Begin
        If (G^.Kind = NODE_ELEM) And (G^.Tag = TAG_BODY) Then
        Begin
          FindBody := G;
          Exit;
        End;
        G := G^.Next;
      End;
    End;
    C := C^.Next;
  End;
End;

{ cadre (iframe) : sa page, chargee et analysee sous l'element, mise en
  page dans la boite du cadre (largeur, hauteur, bordure, marges) et
  decoupee ; sans page : lien vers elle }
Procedure DoIframe(C : PNode; Var S2 : TSt);
Var S : String; B : PNode; W, H, X, Y, Bw, Mw, Mh, D, SCurY, SVGap, SX0, SX1, SAl, SCbX, SCbY, SCbW, SInv : LongInt;
    L : TLineSave; G, O : POp; St3 : TSt; Cs : PStyle;
Begin
  If (C^.First = Nil) Or (FindAttr(C, '#doc') = Nil) Then
  Begin
    S := GetAttr(C, 'src');
    If (S <> '') And Not StartsWith(S, 'javascript:') And Not StartsWith(S, 'about:') Then
    Begin
      S2.Link := LongInt(C); S2.Color := LinkFg; S2.Flags := S2.Flags Or ST_UNDER;
      AddStr('[Cadre : ' + Copy(ResolveUrl(BaseUrl, S), 1, 60) + ']', S2);
    End;
    Exit;
  End;
  If StackLow Then Exit;
  { taille : attributs width et height, ou CSS ; sinon 300 x 150 }
  S := GetAttr(C, 'width');
  W := 300;
  If S <> '' Then
  Begin
    If Pos('%', S) > 0 Then W := (MaxI(8, LX1 - LX0) * SVal(S, 100)) Div 100 Else W := SVal(S, 300);
  End;
  S := GetAttr(C, 'height');
  H := 150;
  If (S <> '') And (Pos('%', S) = 0) Then H := SVal(S, 150);
  Cs := NodeStyle(C);
  If (Cs <> Nil) And (Cs^.HasW = 1) Then W := PctW(Cs^.WPm, Cs^.WPx, LX1 - LX0);
  If (Cs <> Nil) And (Cs^.HasH = 1) Then H := Cs^.Height;
  Bw := 2;
  If (GetAttr(C, 'frameborder') = '0') Or (LowStr(GetAttr(C, 'frameborder')) = 'no') Then Bw := 0;
  If (Cs <> Nil) And (Cs^.BW[0] >= 0) Then Bw := Cs^.BW[0];
  W := MaxI(8, MinI(W, LX1 - LX0 - 2 * Bw)); H := MaxI(8, MinI(H, 4000));
  X := PlaceItem(W + 2 * Bw, S2);
  LineSave(L);
  SCurY := CurY; SVGap := VGap; SX0 := LX0; SX1 := LX1; SAl := CurAlign;
  SCbX := CbX; SCbY := CbY; SCbW := CbW;
  SInv := InvisN;
  G := NewOp(OP_GROUP);
  If G = Nil Then
  Begin
    LineRestore(L);
    Exit;
  End;
  G^.Kind := OP_GROUP;
  Y := CurY;
  G^.X := X; G^.Y := Y; G^.W := W + 2 * Bw; G^.H := H + 2 * Bw;
  { bordure en creux, comme les cadres de Windows }
  If Bw > 0 Then
  Begin
    O := RectOp(X, Y, W + 2 * Bw, Bw, $808080);
    O := RectOp(X, Y, Bw, H + 2 * Bw, $808080);
    O := RectOp(X, Y + H + Bw, W + 2 * Bw, Bw, $FFFFFF);
    O := RectOp(X + W + Bw, Y, Bw, H + 2 * Bw, $FFFFFF);
  End;
  B := FindBody(C^.First);
  { couleurs et fond du corps du document du cadre }
  St3.Color := 0; St3.Back := -1; St3.Link := 0; St3.Scale := 1; St3.Flags := 0; St3.Align := 1;
  St3.Pre := 0; St3.NoWrap := 0;
  D := 1;
  If B^.Tag = TAG_BODY Then D := ApplyStyle(B, St3);
  If St3.Back >= 0 Then O := RectOp(X + Bw, Y + Bw, W, H, St3.Back);
  O := ClipOp(X + Bw, Y + Bw, W, H);
  { marges : marginwidth / marginheight, puis celles du corps }
  Mw := 8; Mh := 8;
  If GetAttr(C, 'marginwidth') <> '' Then Mw := SVal(GetAttr(C, 'marginwidth'), 8);
  If GetAttr(C, 'marginheight') <> '' Then Mh := SVal(GetAttr(C, 'marginheight'), 8);
  If B^.Tag = TAG_BODY Then
  Begin
    If GetAttr(B, 'leftmargin') <> '' Then Mw := SVal(GetAttr(B, 'leftmargin'), Mw);
    If GetAttr(B, 'topmargin') <> '' Then Mh := SVal(GetAttr(B, 'topmargin'), Mh);
    Cs := NodeStyle(B);
    If Cs <> Nil Then
    Begin
      If Cs^.MarL >= 0 Then Mw := Cs^.MarL;
      If Cs^.MarT >= 0 Then Mh := Cs^.MarT;
    End;
  End;
  CbX := X + Bw; CbY := Y + Bw; CbW := W;
  LX0 := X + Bw + Mw; LX1 := MaxI(LX0 + 8, X + Bw + W - Mw);
  CurY := Y + Bw + Mh; VGap := 0; CurAlign := 1;
  If D <> 0 Then FlowChildren(B, St3);
  FlushLine;
  UnclipOp;
  G^.Data := LongInt(OpLast);
  InvisN := SInv;
  CbX := SCbX; CbY := SCbY; CbW := SCbW;
  CurY := SCurY; VGap := SVGap; LX0 := SX0; LX1 := SX1; CurAlign := SAl;
  LineRestore(L);
  PushLine(G);
End;

Procedure DoElem2(C : PNode; Var St : TSt);
Var S2 : TSt; D, SInv, ET, ER, EB, EL : LongInt; Cs : PStyle; HasT, HasB : Boolean;
Begin
  S2 := St;
  D := ApplyStyle(C, S2);
  If D = 0 Then Exit;
  If HasAttr(C, 'id') Or ((C^.Tag = TAG_A) And HasAttr(C, 'name')) Then AddAnchor(C);
  Cs := NodeStyle(C);
  SInv := InvisN;
  If (Cs <> Nil) And (Cs^.InvisK = 2) Then Inc(InvisN);
  If Cs <> Nil Then
  Begin
    If Cs^.NoWrapK = 2 Then S2.NoWrap := 1 Else If Cs^.NoWrapK = 1 Then S2.NoWrap := 0;
  End;
  { flottant ou cellule place par une rangee : bloc }
  If (ForceW >= 0) And (D = 2) And Not (C^.Tag In [TAG_IMG, TAG_INPUT, TAG_SELECT, TAG_TEXTAREA, TAG_BUTTON,
     TAG_BR, TAG_IFRAME]) Then D := 1;
  If (Cs <> Nil) And ((Cs^.PosK = 3) Or (Cs^.PosK = 4)) And (C^.Tag <> TAG_BODY) And (C^.Tag <> TAG_HTML) And
     Not (C^.Tag In [TAG_IMG, TAG_INPUT, TAG_SELECT, TAG_TEXTAREA, TAG_BUTTON, TAG_TABLE, TAG_BR]) Then
    LayAbs(C, S2, Cs)
  Else If (D = 2) And (Cs <> Nil) And (Cs^.DKind = 5) And
          Not (C^.Tag In [TAG_IMG, TAG_INPUT, TAG_SELECT, TAG_TEXTAREA, TAG_BUTTON, TAG_BR, TAG_TABLE,
          TAG_IFRAME]) Then
    LayInlineBlock(C, S2, Cs)
  Else
    Case C^.Tag Of
      TAG_BR : LineBreak(S2);
      TAG_WBR : ;
      TAG_IMG : DoImage(C, S2);
      TAG_INPUT, TAG_SELECT, TAG_TEXTAREA : DoControl(C, S2);
      TAG_BUTTON : If C^.Aux > 0 Then DoControl(C, S2);
      TAG_HR : DoHr(C, S2);
      TAG_TABLE : DoTable(C, S2);
      TAG_IFRAME : DoIframe(C, S2);
    Else
      If D = 2 Then
      Begin
        CssEdges(C, ET, ER, EB, EL, HasT, HasB);
        { element en ligne : marges horizontales CSS de part et d'autre }
        If EL > 0 Then
        Begin
          If PendSpace And (LnN > 0) Then LnW := LnW + CharWs[S2.Scale];
          PendSpace := False;
          LnW := MinI(LnW + EL, MaxI(0, LX1 - LX0 - 8));
        End;
        FlowChildren(C, S2);
        If (ER > 0) And (LnN > 0) Then LnW := MinI(LnW + ER, LX1 - LX0);
      End
      Else LayBlock(C, S2);
    End;
  InvisN := SInv;
End;

Procedure FlowChildren(N : PNode; Var St : TSt);
Var C : PNode; It : TRowItems; NIt : LongInt; Cs : PStyle; RowPar : Boolean;
Begin
  If (N = Nil) Or StackLow Then Exit;
  Cs := NodeStyle(N);
  RowPar := (Cs <> Nil) And (Cs^.DKind = 3);
  C := N^.First;
  While C <> Nil Do
  Begin
    If RowItem(C, RowPar) Then
    Begin
      { flottants, cellules : une rangee }
      NIt := 0;
      While (C <> Nil) And (NIt < 32) And (RowItem(C, RowPar) Or BlankNode(C)) Do
      Begin
        If RowItem(C, RowPar) Then
        Begin
          It[NIt] := C;
          Inc(NIt);
        End;
        C := C^.Next;
      End;
      LayRow(It, NIt, St, RowPar);
      Continue;
    End;
    If C^.Kind = NODE_TEXT Then AddText(C, St)
    Else If C^.Kind = NODE_ELEM Then DoElem(C, St);
    C := C^.Next;
  End;
End;

{ texte source de la page (Affichage - Source de la page) }
{ code source : numeros de ligne et coloration (balises, attributs,
  valeurs, commentaires, entites ; script et style restent du texte) }
Const
  SRC_TEXT = $000000; SRC_TAG = $800080; SRC_ATTR = $A04000; SRC_VAL = $0000C0;
  SRC_COMM = $008000; SRC_ENT = $008080; SRC_NUM = $909090;

Var SrcIndent : LongInt;   { retrait des suites de lignes coupees (pels) }

{ segment de couleur C : remplit la ligne, puis continue sur la suivante,
  alignee sur la colonne du code (apres le numero de ligne) }
Procedure SrcSeg(A, N, C : LongInt; Var St : TSt);
Var Cw, Room, Fit : LongInt;
Begin
  If N <= 0 Then Exit;
  St.Color := C;
  Cw := CharWs[St.Scale];
  While N > 0 Do
  Begin
    Room := (LX1 - LX0 - LnW) Div Cw;
    If Room < 1 Then
    Begin
      FlushLine;
      LnW := MinI(SrcIndent, MaxI(0, LX1 - LX0 - 8 * Cw));
      Room := MaxI(1, (LX1 - LX0 - LnW) Div Cw);
    End;
    Fit := MinI(N, Room);
    AddWord(A, Fit, St);
    A := A + Fit; N := N - Fit;
  End;
End;

Function SrcIs(P : LongInt; W : String) : Boolean;
Var K : LongInt;
Begin
  SrcIs := False;
  If P + Length(W) > SrcLen Then Exit;
  For K := 1 To Length(W) Do
    If (RdB(SrcBuf + P + K - 1) Or $20) <> (Ord(W[K]) Or $20) Then Exit;
  SrcIs := True;
End;

Procedure LayoutSource(Width : LongInt);
Var St : TSt; I, J, L, E, P, C, Ch, Run, RunC, State, Nx : LongInt; Tn, Raw : String; Num : String;
    QOpen, Closing : Boolean;
Begin
  St.Back := -1; St.Link := 0; St.Scale := 1; St.Flags := ST_MONO; St.Align := 1;
  St.Pre := 1; St.NoWrap := 0;
  State := 0; Tn := ''; Closing := False; Raw := ''; QOpen := False;
  If PlainText Then SrcIndent := 0 Else SrcIndent := 6 * CharWs[1];
  I := 0; L := 0;
  While (I < SrcLen) And (L < 20000) Do
  Begin
    E := I;
    While (E < SrcLen) And (RdB(SrcBuf + E) <> 10) Do Inc(E);
    J := E;
    If (J > I) And (RdB(SrcBuf + J - 1) = 13) Then Dec(J);
    { numero de ligne }
    If Not PlainText Then
    Begin
      Num := IStr(L + 1);
      While Length(Num) < 5 Do Num := ' ' + Num;
      Num := Num + ' ';
      P := LaStr(Num);
      If P <> 0 Then SrcSeg(P, Length(Num), SRC_NUM, St);
    End;
    Run := I; RunC := SRC_TEXT;
    P := I;
    While P < J Do
    Begin
      Ch := RdB(SrcBuf + P);
      Nx := 1;
      If PlainText Then C := SRC_TEXT
      Else
        Case State Of
          0 :
            If Raw <> '' Then
            Begin
              { contenu de script/style : jusqu'a la balise fermante }
              If (Ch = 60) And SrcIs(P, '</' + Raw) Then
              Begin
                Raw := ''; State := 1; Tn := ''; Closing := False; C := SRC_TAG;
              End
              Else C := SRC_TEXT;
            End
            Else If (Ch = 60) And SrcIs(P, '<!--') Then
            Begin
              State := 5; C := SRC_COMM; Nx := 4;
            End
            Else If Ch = 60 Then
            Begin
              State := 1; Tn := ''; Closing := False; C := SRC_TAG;
            End
            Else If Ch = 38 Then
            Begin
              State := 7; C := SRC_ENT;
            End
            Else C := SRC_TEXT;
          1 :
            Begin
              C := SRC_TAG;
              If (Ch = 32) Or (Ch = 9) Or (Ch = 13) Then
              Begin
                State := 2; C := SRC_TEXT;
              End
              Else If Ch = 62 Then
              Begin
                State := 0;
                If ((Tn = 'script') Or (Tn = 'style')) And Not Closing Then Raw := Tn;
              End
              Else If (Ch = 47) And (Tn = '') Then Closing := True
              Else If (Ch <> 47) And (Length(Tn) < 20) Then Tn := Tn + Chr(Ch Or $20);
            End;
          2 :
            If Ch = 62 Then
            Begin
              C := SRC_TAG; State := 0;
              If ((Tn = 'script') Or (Tn = 'style')) And Not Closing Then Raw := Tn;
            End
            Else If Ch = 47 Then C := SRC_TAG
            Else If Ch = 61 Then
            Begin
              C := SRC_TEXT;
              Nx := 1;
              { valeur : guillemets, apostrophes ou mot }
              QOpen := False;
              If (P + 1 < J) And (RdB(SrcBuf + P + 1) = 34) Then State := 3
              Else If (P + 1 < J) And (RdB(SrcBuf + P + 1) = 39) Then State := 4
              Else State := 6;
            End
            Else If (Ch = 32) Or (Ch = 9) Then C := SRC_TEXT
            Else C := SRC_ATTR;
          3, 4 :
            Begin
              C := SRC_VAL;
              If ((State = 3) And (Ch = 34)) Or ((State = 4) And (Ch = 39)) Then
              Begin
                If QOpen Then State := 2 Else QOpen := True;
              End;
            End;
          5 :
            Begin
              C := SRC_COMM;
              If (Ch = 45) And SrcIs(P, '-->') Then
              Begin
                Nx := 3; State := 0;
              End;
            End;
          6 :
            If (Ch = 32) Or (Ch = 9) Then
            Begin
              C := SRC_TEXT; State := 2;
            End
            Else If Ch = 62 Then
            Begin
              C := SRC_TAG; State := 0;
              If ((Tn = 'script') Or (Tn = 'style')) And Not Closing Then Raw := Tn;
            End
            Else C := SRC_VAL;
          7 :
            Begin
              C := SRC_ENT;
              If Ch = 59 Then State := 0
              Else If Not (Chr(Ch) In ['a'..'z', 'A'..'Z', '0'..'9', '#']) Then
              Begin
                State := 0; C := SRC_TEXT;
                If Ch = 60 Then
                Begin
                  State := 1; Tn := ''; Closing := False; C := SRC_TAG;
                End;
              End;
            End;
        Else
          C := SRC_TEXT;
        End;
      If C <> RunC Then
      Begin
        SrcSeg(SrcBuf + Run, P - Run, RunC, St);
        Run := P; RunC := C;
      End;
      If P + Nx > J Then Nx := J - P;
      If Nx < 1 Then Nx := 1;
      P := P + Nx;
    End;
    SrcSeg(SrcBuf + Run, J - Run, RunC, St);
    LineBreak(St);
    I := E + 1;
    Inc(L);
  End;
  FlushLine;
End;

{ mise en page complete pour une largeur de Width pels }
Procedure Layout(Width : LongInt);
Var St : TSt; B : PNode;
Begin
  LaUsed := 0;
  OpFirst := Nil; OpLast := Nil;
  Inc(LayGen);
  TabDepth := 0; ListLvl := 0; NAnch := 0;
  LX0 := 8; LX1 := MaxI(LX0 + 64, Width - 8);
  CurY := 8; CurAlign := 1; VGap := 8;
  LnN := 0; LnW := 0; PendSpace := False;
  CurElem := Nil;
  PageW := Width;
  CbX := 0; CbY := 0; CbW := Width; InvisN := 0; ForceW := -1;
  If ViewSource Then LayoutSource(Width)
  Else If Root <> Nil Then
  Begin
    St.Color := PageFg; St.Back := -1; St.Link := 0; St.Scale := 1; St.Flags := 0; St.Align := 1;
    St.Pre := 0; St.NoWrap := 0;
    FlowChildren(Root, St);
    FlushLine;
  End;
  PageH := CurY + 16;
End;

{ remonte a l'element <a> ou <iframe> d'un lien : adresse cible }
Function LinkUrl(L : LongInt) : String;
Var N : PNode; S : String;
Begin
  LinkUrl := '';
  If L = 0 Then Exit;
  N := Pointer(L);
  If N^.Tag = TAG_IFRAME Then S := GetAttr(N, 'src') Else S := GetAttr(N, 'href');
  LinkUrl := ResolveUrl(BaseUrl, S);
End;

{ ==================================================================== }
{ Images : GIF, PNG, JPEG (de base) et BMP (d'apres les decodeurs du    }
{ navigateur d'origine) ; resultat : pels 24 bits (B, V, R) de bas   }
{ en haut, dessines par GpiDrawBits. Chaque lecture est bornee : un     }
{ fichier tronque ou corrompu donne une image ignoree, sans plantage.   }
{ ==================================================================== }

Const
  IMG_MAXPIX = 1500000;          { pels au plus (1,5 million) }
  SCRATCH = 8388608;             { memoire de travail des decodeurs }

Type
  THArr = Array[0..319] Of LongInt;

Var
  ScBase, ScUsed : LongInt;
  IErr : Boolean;
  IW, IH, IPix, IStride : LongInt;
  IMaskA, ICur : LongInt;         { masque de l'image en cours, son indice }
  { LZW (GIF) }
  LzPre : Array[0..4095] Of LongInt;
  LzSuf : Array[0..4095] Of LongInt;
  LzStk : Array[0..4199] Of LongInt;
  { inflate }
  InSrc, InLen, InPos, InBit, InCnt : LongInt;
  OutBuf, OutCap, OutPos : LongInt;
  HLenCnt, HLenSym, HDstCnt, HDstSym, HLens : THArr;
  { JPEG (tableaux a une dimension : table * taille + indice) }
  JQ : Array[0..255] Of LongInt;
  JHBits : Array[0..143] Of LongInt;
  JHVal : Array[0..2047] Of LongInt;
  JHMax, JHMin, JHPtr : Array[0..143] Of LongInt;
  JNComp, JHmx, JVmx, JRst : LongInt;
  JCid, JCh, JCv, JCq, JCtd, JCta, JCpred, JCplane, JCw, JCh2 : Array[0..3] Of LongInt;
  JBitBuf, JBitCnt, JPos, JEnd : LongInt;
  JBlk, JTmp, JCos, JRow : Array[0..63] Of LongInt;

Procedure ScratchInit;
Begin
  ScBase := 0;
  ScBase := MemAlloc(SCRATCH);
  ScUsed := 0;
End;

Function ScAlloc(N : LongInt) : LongInt;
Begin
  ScAlloc := 0;
  N := (N + 3) And Not 3;
  If (ScBase = 0) Or (N <= 0) Or (ScUsed + N > SCRATCH) Then
  Begin
    IErr := True;
    Exit;
  End;
  ScAlloc := ScBase + ScUsed;
  ScUsed := ScUsed + N;
End;

{ octet I du fichier image (0 et erreur au-dela de la fin) }
Function IB(I : LongInt) : LongInt;
Begin
  If (I < 0) Or (I >= ImgLen) Then
  Begin
    IErr := True;
    IB := 0;
  End
  Else IB := RdB(ImgBuf + I);
End;

Function IW16(I : LongInt) : LongInt;
Begin
  IW16 := IB(I) Or (IB(I + 1) Shl 8);
End;

Function IB16(I : LongInt) : LongInt;
Begin
  IB16 := (IB(I) Shl 8) Or IB(I + 1);
End;

Function IL32(I : LongInt) : LongInt;
Begin
  IL32 := IB(I) Or (IB(I + 1) Shl 8) Or (IB(I + 2) Shl 16) Or (IB(I + 3) Shl 24);
End;

Function IB32(I : LongInt) : LongInt;
Begin
  IB32 := (IB(I) Shl 24) Or (IB(I + 1) Shl 16) Or (IB(I + 2) Shl 8) Or IB(I + 3);
End;

{ image de destination W x H (pels mis au fond de la page) }
Function NewImage(I, W, H : LongInt) : Boolean;
Var A, Bg, K : LongInt;
Begin
  NewImage := False;
  If (W <= 0) Or (H <= 0) Or (W > 4000) Or (H > 4000) Or (W * H > IMG_MAXPIX) Then Exit;
  { 24 bits par pel (B, V, R), lignes alignees sur 4 octets, de bas en
    haut : DIB de Windows (BITMAPINFOHEADER de 40 octets) }
  IStride := ((W * 3 + 3) Div 4) * 4;
  A := ArAlloc(IStride * H + 40);
  If A = 0 Then Exit;
  ImBmi[I] := A;
  MemFill(A, 40, 0);
  WrL(A, 40); WrL(A + 4, W); WrL(A + 8, H); WrL(A + 12, 1 Or (24 Shl 16));
  ImBits[I] := A + 40;
  ImW[I] := W; ImH[I] := H;
  IW := W; IH := H; IPix := A + 40;
  IMaskA := 0; ICur := I; ImMask[I] := 0;
  Bg := PageBg;
  For K := 0 To W - 1 Do
  Begin
    WrB(IPix + K * 3, Bg And 255); WrB(IPix + K * 3 + 1, (Bg Shr 8) And 255); WrB(IPix + K * 3 + 2, (Bg Shr 16) And 255);
  End;
  For K := 1 To H - 1 Do MemCopy(IPix, IPix + K * IStride, IStride);
  NewImage := True;
End;

{ image avec transparence : masque (blanc partout : transparent) ;
  chaque pel ecrit devient opaque (noir dans le masque). Au dessin,
  seuls les pels opaques sont copies (BlitImg). }
Procedure MaskInit;
Var A : LongInt;
Begin
  If IMaskA <> 0 Then Exit;
  A := ArAlloc(IStride * IH);
  If A = 0 Then Exit;
  MemFill(A, IStride * IH, 255);
  MemFill(IPix, IStride * IH, 0);
  IMaskA := A;
  ImMask[ICur] := A;
End;

{ pel (X, Y depuis le haut) en RVB }
Procedure PutPel(X, Y, Rgb : LongInt);
Var A : LongInt;
Begin
  If (X < 0) Or (Y < 0) Or (X >= IW) Or (Y >= IH) Then Exit;
  If IMaskA <> 0 Then
  Begin
    A := IMaskA + (IH - 1 - Y) * IStride + X * 3;
    WrB(A, 0); WrB(A + 1, 0); WrB(A + 2, 0);
  End;
  A := IPix + (IH - 1 - Y) * IStride + X * 3;
  WrB(A, Rgb And 255); WrB(A + 1, (Rgb Shr 8) And 255); WrB(A + 2, (Rgb Shr 16) And 255);
End;

{ pel avec transparence A (0..255) sur le fond de la page }
Procedure PutPelA(X, Y, Rgb, A : LongInt);
Var R, G, B, Bg : LongInt;
Begin
  If A >= 255 Then
  Begin
    PutPel(X, Y, Rgb);
    Exit;
  End;
  If A <= 0 Then Exit;
  { avec masque : transparent sous la moitie, opaque au-dessus }
  If IMaskA <> 0 Then
  Begin
    If A >= 128 Then PutPel(X, Y, Rgb);
    Exit;
  End;
  Bg := PageBg;
  R := (((Rgb Shr 16) And 255) * A + ((Bg Shr 16) And 255) * (255 - A)) Div 255;
  G := (((Rgb Shr 8) And 255) * A + ((Bg Shr 8) And 255) * (255 - A)) Div 255;
  B := ((Rgb And 255) * A + (Bg And 255) * (255 - A)) Div 255;
  PutPel(X, Y, (R Shl 16) Or (G Shl 8) Or B);
End;

{ --- GIF (premiere image ; transparence) --- }

Function DecodeGif(Ix : LongInt) : Boolean;
Var P, Flags, Gct, GctN, LctN, Pal, Trans, L, T, W, H, Inter, MinCode, Data, DLen, N, K,
    Clear, Eoi, Avail, CodeSize, CodeMask, OldCode, Code, InCode, First, Sp, Bits, BitCnt, DPos, X, Y,
    Pass, Step, Cnt : LongInt; Stop : Boolean;
Begin
  DecodeGif := False;
  If Not NewImage(Ix, IW16(6), IW16(8)) Then Exit;
  Flags := IB(10);
  P := 13; Gct := 0; GctN := 0;
  If (Flags And $80) <> 0 Then
  Begin
    Gct := P; GctN := 2 Shl (Flags And 7);
    P := P + 3 * GctN;
  End;
  Trans := -1;
  Repeat
    If IErr Or (P >= ImgLen) Then Exit;
    K := IB(P);
    If K = $21 Then
    Begin
      { extension : controle graphique (transparence) }
      If (IB(P + 1) = $F9) And ((IB(P + 3) And 1) <> 0) Then Trans := IB(P + 6);
      P := P + 2;
      While (P < ImgLen) And (IB(P) <> 0) Do P := P + IB(P) + 1;
      Inc(P);
    End
    Else If K = $2C Then Break
    Else Exit;
  Until False;
  L := IW16(P + 1); T := IW16(P + 3); W := IW16(P + 5); H := IW16(P + 7); Flags := IB(P + 9);
  P := P + 10;
  Pal := Gct; LctN := GctN;
  If (Flags And $80) <> 0 Then
  Begin
    Pal := P; LctN := 2 Shl (Flags And 7);
    P := P + 3 * LctN;
  End;
  Inter := Flags And $40;
  If (Pal = 0) Or (W <= 0) Or (H <= 0) Then Exit;
  If Trans >= 0 Then MaskInit;
  MinCode := IB(P);
  Inc(P);
  If (MinCode < 2) Or (MinCode > 11) Then Exit;
  { donnees LZW : sous-blocs concatenes }
  Data := ScAlloc(ImgLen);
  If Data = 0 Then Exit;
  DLen := 0;
  While (P < ImgLen) And (IB(P) <> 0) Do
  Begin
    N := IB(P);
    For K := 1 To N Do
      If P + K < ImgLen Then
      Begin
        WrB(Data + DLen, IB(P + K));
        Inc(DLen);
      End;
    P := P + N + 1;
  End;
  { decodage LZW }
  Clear := 1 Shl MinCode; Eoi := Clear + 1;
  Avail := Clear + 2; CodeSize := MinCode + 1; CodeMask := (1 Shl CodeSize) - 1;
  OldCode := -1; First := 0; Sp := 0;
  For K := 0 To 4095 Do
  Begin
    LzPre[K] := -1;
    If K < Clear Then LzSuf[K] := K Else LzSuf[K] := 0;
  End;
  Bits := 0; BitCnt := 0; DPos := 0;
  X := 0; Y := 0; Pass := 0;
  If Inter <> 0 Then Step := 8 Else Step := 1;
  Cnt := 0; Stop := False;
  While (Y < H) And (Cnt < W * H) And Not Stop Do
  Begin
    If Sp = 0 Then
    Begin
      While BitCnt < CodeSize Do
      Begin
        If DPos >= DLen Then
        Begin
          Stop := True;
          Break;
        End;
        Bits := Bits Or (RdB(Data + DPos) Shl BitCnt);
        Inc(DPos);
        BitCnt := BitCnt + 8;
      End;
      If Stop Then Break;
      Code := Bits And CodeMask;
      Bits := Bits Shr CodeSize;
      BitCnt := BitCnt - CodeSize;
      If Code = Clear Then
      Begin
        CodeSize := MinCode + 1; CodeMask := (1 Shl CodeSize) - 1; Avail := Clear + 2; OldCode := -1;
        Continue;
      End;
      If Code = Eoi Then Break;
      If OldCode = -1 Then
      Begin
        If Code >= Clear Then Break;
        LzStk[Sp] := LzSuf[Code]; Inc(Sp);
        OldCode := Code; First := Code;
      End
      Else
      Begin
        InCode := Code;
        If Code >= Avail Then
        Begin
          If Code > Avail Then Break;
          LzStk[Sp] := First; Inc(Sp);
          Code := OldCode;
        End;
        While (Code >= Clear) And (Sp < 4096) Do
        Begin
          LzStk[Sp] := LzSuf[Code]; Inc(Sp);
          Code := LzPre[Code];
          If Code < 0 Then Break;
        End;
        If (Code < 0) Or (Sp >= 4096) Then Break;
        First := LzSuf[Code];
        LzStk[Sp] := First; Inc(Sp);
        If Avail < 4096 Then
        Begin
          LzPre[Avail] := OldCode; LzSuf[Avail] := First;
          Inc(Avail);
          If ((Avail And CodeMask) = 0) And (Avail < 4096) Then
          Begin
            Inc(CodeSize);
            CodeMask := (1 Shl CodeSize) - 1;
          End;
        End;
        OldCode := InCode;
      End;
    End;
    { pel suivant }
    Dec(Sp);
    K := LzStk[Sp];
    If (K <> Trans) And (K < LctN) Then
      PutPel(L + X, T + Y, (IB(Pal + K * 3) Shl 16) Or (IB(Pal + K * 3 + 1) Shl 8) Or IB(Pal + K * 3 + 2));
    Inc(Cnt);
    Inc(X);
    If X >= W Then
    Begin
      X := 0;
      Y := Y + Step;
      If (Inter <> 0) And (Y >= H) Then
      Begin
        Inc(Pass);
        Case Pass Of
          1 :
            Begin
              Y := 4; Step := 8;
            End;
          2 :
            Begin
              Y := 2; Step := 4;
            End;
          3 :
            Begin
              Y := 1; Step := 2;
            End;
        End;
      End;
    End;
  End;
  DecodeGif := Cnt > 0;
End;

{ --- inflate (zlib, RFC 1950 / 1951 ; d'apres "puff" de Mark Adler) --- }

Function GetBit : LongInt;
Begin
  If InCnt = 0 Then
  Begin
    If InPos >= InLen Then
    Begin
      IErr := True;
      GetBit := 0;
      Exit;
    End;
    InBit := RdB(InSrc + InPos);
    Inc(InPos);
    InCnt := 8;
  End;
  GetBit := InBit And 1;
  InBit := InBit Shr 1;
  Dec(InCnt);
End;

Function GetBits(N : LongInt) : LongInt;
Var V, K : LongInt;
Begin
  V := 0;
  For K := 0 To N - 1 Do V := V Or (GetBit Shl K);
  GetBits := V;
End;

{ table de Huffman canonique : nombre de codes par longueur (Cnt[1..15])
  et symboles dans l'ordre des codes (Sym) }
Procedure HBuild(Var Cnt, Sym, Lens : THArr; N : LongInt);
Var Offs : Array[0..16] Of LongInt; K : LongInt;
Begin
  For K := 0 To 15 Do Cnt[K] := 0;
  For K := 0 To N - 1 Do Inc(Cnt[Lens[K] And 15]);
  Cnt[0] := 0;
  Offs[1] := 0;
  For K := 1 To 14 Do Offs[K + 1] := Offs[K] + Cnt[K];
  For K := 0 To N - 1 Do
    If Lens[K] <> 0 Then
    Begin
      Sym[Offs[Lens[K]]] := K;
      Inc(Offs[Lens[K]]);
    End;
End;

{ un symbole (D = 0 : longueurs et litteraux, D = 1 : distances) }
Function HDecode(D : LongInt) : LongInt;
Var Code, First, Idx, Len, Count : LongInt;
Begin
  Code := 0; First := 0; Idx := 0;
  For Len := 1 To 15 Do
  Begin
    Code := Code Or GetBit;
    If D = 0 Then Count := HLenCnt[Len] Else Count := HDstCnt[Len];
    If Code - Count < First Then
    Begin
      If D = 0 Then HDecode := HLenSym[Idx + (Code - First)] Else HDecode := HDstSym[Idx + (Code - First)];
      Exit;
    End;
    Idx := Idx + Count;
    First := (First + Count) Shl 1;
    Code := Code Shl 1;
    If IErr Then Break;
  End;
  IErr := True;
  HDecode := -1;
End;

Procedure OutByte(B : LongInt);
Begin
  If OutPos < OutCap Then WrB(OutBuf + OutPos, B) Else IErr := True;
  Inc(OutPos);
End;

Const
  LBase : Array[0..28] Of LongInt = (3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99,
                                     115, 131, 163, 195, 227, 258);
  LExt : Array[0..28] Of LongInt = (0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0);
  DBase : Array[0..29] Of LongInt = (1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025,
                                     1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577);
  DExt : Array[0..29] Of LongInt = (0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11,
                                    12, 12, 13, 13);
  CLOrd : Array[0..18] Of LongInt = (16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15);

Procedure InflateCodes;
Var S, L, D, K : LongInt;
Begin
  Repeat
    S := HDecode(0);
    If IErr Or (S < 0) Then Exit;
    If S < 256 Then OutByte(S)
    Else If S > 256 Then
    Begin
      S := S - 257;
      If S > 28 Then
      Begin
        IErr := True;
        Exit;
      End;
      L := LBase[S] + GetBits(LExt[S]);
      S := HDecode(1);
      If (S < 0) Or (S > 29) Then
      Begin
        IErr := True;
        Exit;
      End;
      D := DBase[S] + GetBits(DExt[S]);
      If D > OutPos Then
      Begin
        IErr := True;
        Exit;
      End;
      For K := 1 To L Do
      Begin
        If OutPos < OutCap Then WrB(OutBuf + OutPos, RdB(OutBuf + OutPos - D)) Else IErr := True;
        Inc(OutPos);
      End;
    End;
  Until (S = 256) Or IErr;
End;

Function Inflate(Src, SLen, Dst, DCap : LongInt) : LongInt;
Var Last, Typ, K, N, NLen, NDist, NCode, S, Rep, Prev : LongInt;
Begin
  InSrc := Src; InLen := SLen; InPos := 0; InCnt := 0; InBit := 0;
  OutBuf := Dst; OutCap := DCap; OutPos := 0;
  Repeat
    Last := GetBit;
    Typ := GetBits(2);
    If Typ = 0 Then
    Begin
      { bloc stocke }
      InCnt := 0;
      If InPos + 4 > InLen Then
      Begin
        IErr := True;
        Break;
      End;
      N := RdB(InSrc + InPos) Or (RdB(InSrc + InPos + 1) Shl 8);
      InPos := InPos + 4;
      For K := 1 To N Do
      Begin
        If InPos >= InLen Then
        Begin
          IErr := True;
          Break;
        End;
        OutByte(RdB(InSrc + InPos));
        Inc(InPos);
      End;
    End
    Else If Typ = 1 Then
    Begin
      { codes fixes }
      For K := 0 To 143 Do HLens[K] := 8;
      For K := 144 To 255 Do HLens[K] := 9;
      For K := 256 To 279 Do HLens[K] := 7;
      For K := 280 To 287 Do HLens[K] := 8;
      HBuild(HLenCnt, HLenSym, HLens, 288);
      For K := 0 To 29 Do HLens[K] := 5;
      HBuild(HDstCnt, HDstSym, HLens, 30);
      InflateCodes;
    End
    Else If Typ = 2 Then
    Begin
      { codes dynamiques }
      NLen := GetBits(5) + 257; NDist := GetBits(5) + 1; NCode := GetBits(4) + 4;
      If (NLen > 286) Or (NDist > 30) Then
      Begin
        IErr := True;
        Break;
      End;
      For K := 0 To 18 Do HLens[K] := 0;
      For K := 0 To NCode - 1 Do HLens[CLOrd[K]] := GetBits(3);
      HBuild(HLenCnt, HLenSym, HLens, 19);
      K := 0;
      While (K < NLen + NDist) And Not IErr Do
      Begin
        S := HDecode(0);
        If S < 0 Then Break;
        If S < 16 Then
        Begin
          HLens[K] := S;
          Inc(K);
        End
        Else
        Begin
          Prev := 0;
          If S = 16 Then
          Begin
            If K = 0 Then
            Begin
              IErr := True;
              Break;
            End;
            Prev := HLens[K - 1];
            Rep := 3 + GetBits(2);
          End
          Else If S = 17 Then Rep := 3 + GetBits(3)
          Else Rep := 11 + GetBits(7);
          If K + Rep > NLen + NDist Then
          Begin
            IErr := True;
            Break;
          End;
          While Rep > 0 Do
          Begin
            HLens[K] := Prev;
            Inc(K); Dec(Rep);
          End;
        End;
      End;
      If IErr Then Break;
      HBuild(HLenCnt, HLenSym, HLens, NLen);
      For K := 0 To NDist - 1 Do HLens[K] := HLens[NLen + K];
      HBuild(HDstCnt, HDstSym, HLens, NDist);
      InflateCodes;
    End
    Else IErr := True;
  Until (Last = 1) Or IErr;
  Inflate := OutPos;
End;

{ --- PNG --- }

Function Paeth(A, B, C : LongInt) : LongInt;
Var P, Pa, Pb, Pc : LongInt;
Begin
  P := A + B - C;
  Pa := Abs(P - A); Pb := Abs(P - B); Pc := Abs(P - C);
  If (Pa <= Pb) And (Pa <= Pc) Then Paeth := A
  Else If Pb <= Pc Then Paeth := B
  Else Paeth := C;
End;

{ defiltrage de H lignes de RowB octets (filtre en tete de ligne), Bpp
  octets par pel }
Function Unfilter(Src, RowB, H, Bpp : LongInt) : Boolean;
Var Y, X, F, R, Pr, A, B, C, V : LongInt;
Begin
  Unfilter := False;
  For Y := 0 To H - 1 Do
  Begin
    R := Src + Y * (RowB + 1);
    F := RdB(R);
    Inc(R);
    If Y > 0 Then Pr := Src + (Y - 1) * (RowB + 1) + 1 Else Pr := 0;
    If F > 4 Then Exit;
    If F <> 0 Then
      For X := 0 To RowB - 1 Do
      Begin
        If X >= Bpp Then A := RdB(R + X - Bpp) Else A := 0;
        If Pr <> 0 Then B := RdB(Pr + X) Else B := 0;
        If (Pr <> 0) And (X >= Bpp) Then C := RdB(Pr + X - Bpp) Else C := 0;
        V := RdB(R + X);
        Case F Of
          1 : V := V + A;
          2 : V := V + B;
          3 : V := V + (A + B) Div 2;
          4 : V := V + Paeth(A, B, C);
        End;
        WrB(R + X, V And 255);
      End;
  End;
  Unfilter := True;
End;

Var
  PngCT, PngBD, PngPal, PngPalN, PngTrns, PngTrnsN : LongInt;

{ pel X d'une ligne defiltree -> RVB et alpha }
Procedure PngPel(R, X : LongInt; Var Rgb, A : LongInt);
Var V, Sh, Mx, G : LongInt;
Begin
  A := 255; Rgb := 0;
  Case PngCT Of
    0, 3 :
      Begin
        If PngBD = 8 Then V := RdB(R + X)
        Else If PngBD = 16 Then V := RdB(R + X * 2)
        Else
        Begin
          Sh := 8 - PngBD - (X * PngBD) Mod 8;
          V := (RdB(R + (X * PngBD) Div 8) Shr Sh) And ((1 Shl PngBD) - 1);
        End;
        If PngCT = 3 Then
        Begin
          If V < PngPalN Then Rgb := (IB(PngPal + V * 3) Shl 16) Or (IB(PngPal + V * 3 + 1) Shl 8) Or IB(PngPal + V * 3 + 2);
          If V < PngTrnsN Then A := IB(PngTrns + V);
        End
        Else
        Begin
          If PngBD < 8 Then
          Begin
            Mx := (1 Shl PngBD) - 1;
            G := (V * 255) Div Mx;
          End
          Else G := V;
          Rgb := (G Shl 16) Or (G Shl 8) Or G;
          If (PngTrnsN >= 2) And (PngBD < 8) And (V = (IB(PngTrns + 1) And ((1 Shl PngBD) - 1))) Then A := 0;
          If (PngTrnsN >= 2) And (PngBD = 8) And (V = IB(PngTrns + 1)) Then A := 0;
        End;
      End;
    2 :
      If PngBD = 8 Then Rgb := (RdB(R + X * 3) Shl 16) Or (RdB(R + X * 3 + 1) Shl 8) Or RdB(R + X * 3 + 2)
      Else Rgb := (RdB(R + X * 6) Shl 16) Or (RdB(R + X * 6 + 2) Shl 8) Or RdB(R + X * 6 + 4);
    4 :
      If PngBD = 8 Then
      Begin
        G := RdB(R + X * 2); A := RdB(R + X * 2 + 1);
        Rgb := (G Shl 16) Or (G Shl 8) Or G;
      End
      Else
      Begin
        G := RdB(R + X * 4); A := RdB(R + X * 4 + 2);
        Rgb := (G Shl 16) Or (G Shl 8) Or G;
      End;
    6 :
      If PngBD = 8 Then
      Begin
        Rgb := (RdB(R + X * 4) Shl 16) Or (RdB(R + X * 4 + 1) Shl 8) Or RdB(R + X * 4 + 2);
        A := RdB(R + X * 4 + 3);
      End
      Else
      Begin
        Rgb := (RdB(R + X * 8) Shl 16) Or (RdB(R + X * 8 + 2) Shl 8) Or RdB(R + X * 8 + 4);
        A := RdB(R + X * 8 + 6);
      End;
  End;
End;

Const
  AX0 : Array[0..6] Of LongInt = (0, 4, 0, 2, 0, 1, 0);
  AY0 : Array[0..6] Of LongInt = (0, 0, 4, 0, 2, 0, 1);
  ADX : Array[0..6] Of LongInt = (8, 8, 4, 4, 2, 2, 1);
  ADY : Array[0..6] Of LongInt = (8, 8, 8, 4, 4, 2, 2);

Function DecodePng(Ix : LongInt) : Boolean;
Var P, L, T, W, H, Inter, Idat, ILen, Raw, RawCap, Got, Chans, BitsPx, Bpp, RowB, Y, X, Rgb, A, Pass, Pw, Ph,
    Off, Px0, Py0, Dx, Dy : LongInt;
Begin
  DecodePng := False;
  W := IB32(16); H := IB32(20); PngBD := IB(24); PngCT := IB(25); Inter := IB(28);
  If (W <= 0) Or (H <= 0) Or (W > 4000) Or (H > 4000) Or (W * H > IMG_MAXPIX) Then Exit;
  Case PngCT Of
    0, 3 : Chans := 1;
    2 : Chans := 3;
    4 : Chans := 2;
    6 : Chans := 4;
  Else
    Exit;
  End;
  If Not (PngBD In [1, 2, 4, 8, 16]) Then Exit;
  BitsPx := Chans * PngBD;
  Bpp := MaxI(1, BitsPx Div 8);
  { morceaux : PLTE, tRNS, IDAT }
  PngPal := 0; PngPalN := 0; PngTrns := 0; PngTrnsN := 0;
  Idat := ScAlloc(ImgLen);
  If Idat = 0 Then Exit;
  ILen := 0;
  P := 8;
  While (P + 8 <= ImgLen) And Not IErr Do
  Begin
    L := IB32(P); T := IB32(P + 4);
    If (L < 0) Or (P + 12 + L > ImgLen) Then Break;
    If T = $504C5445 Then
    Begin
      PngPal := P + 8; PngPalN := L Div 3;
    End
    Else If T = $74524E53 Then
    Begin
      PngTrns := P + 8; PngTrnsN := L;
    End
    Else If T = $49444154 Then
    Begin
      MemCopy(ImgBuf + P + 8, Idat + ILen, L);
      ILen := ILen + L;
    End
    Else If T = $49454E44 Then Break;
    P := P + 12 + L;
  End;
  IErr := False;
  If (ILen < 3) Or ((PngCT = 3) And (PngPal = 0)) Then Exit;
  { taille des donnees decompressees }
  RawCap := ((W * BitsPx + 7) Div 8 + 1) * H;
  If Inter <> 0 Then RawCap := RawCap * 2 + 64;
  Raw := ScAlloc(RawCap + 16);
  If Raw = 0 Then Exit;
  Got := Inflate(Idat + 2, ILen - 2, Raw, RawCap + 16);
  IErr := False;
  If Got <= 0 Then Exit;
  If Not NewImage(Ix, W, H) Then Exit;
  If (PngCT = 4) Or (PngCT = 6) Or (PngTrns <> 0) Then MaskInit;
  If Inter = 0 Then
  Begin
    RowB := (W * BitsPx + 7) Div 8;
    If Got < (RowB + 1) * H Then H := Got Div (RowB + 1);
    If Not Unfilter(Raw, RowB, H, Bpp) Then Exit;
    For Y := 0 To H - 1 Do
      For X := 0 To W - 1 Do
      Begin
        PngPel(Raw + Y * (RowB + 1) + 1, X, Rgb, A);
        PutPelA(X, Y, Rgb, A);
      End;
  End
  Else
  Begin
    { Adam7 : sept passes }
    Off := 0;
    For Pass := 0 To 6 Do
    Begin
      Px0 := AX0[Pass]; Py0 := AY0[Pass]; Dx := ADX[Pass]; Dy := ADY[Pass];
      If W > Px0 Then Pw := (W - Px0 + Dx - 1) Div Dx Else Pw := 0;
      If H > Py0 Then Ph := (H - Py0 + Dy - 1) Div Dy Else Ph := 0;
      If (Pw = 0) Or (Ph = 0) Then Continue;
      RowB := (Pw * BitsPx + 7) Div 8;
      If Off + (RowB + 1) * Ph > Got Then Break;
      If Not Unfilter(Raw + Off, RowB, Ph, Bpp) Then Exit;
      For Y := 0 To Ph - 1 Do
        For X := 0 To Pw - 1 Do
        Begin
          PngPel(Raw + Off + Y * (RowB + 1) + 1, X, Rgb, A);
          PutPelA(Px0 + X * Dx, Py0 + Y * Dy, Rgb, A);
        End;
      Off := Off + (RowB + 1) * Ph;
    End;
  End;
  DecodePng := True;
End;

{ --- BMP (1, 4, 8, 24 et 32 bits, non compresse) --- }

Function DecodeBmp(Ix : LongInt) : Boolean;
Var Hd, W, H, Bpp, Cmp, Pal, PalSz, Bits, Stride, X, Y, Yy, V, A, Top : LongInt;
Begin
  DecodeBmp := False;
  Hd := 14;
  If IL32(Hd) = 12 Then
  Begin
    W := IW16(Hd + 4); H := IW16(Hd + 6); Bpp := IW16(Hd + 10); Cmp := 0; PalSz := 3;
  End
  Else
  Begin
    W := IL32(Hd + 4); H := IL32(Hd + 8); Bpp := IW16(Hd + 14); Cmp := IL32(Hd + 16); PalSz := 4;
  End;
  Top := 0;
  If H < 0 Then
  Begin
    H := -H; Top := 1;
  End;
  If Not (Bpp In [1, 4, 8, 24, 32]) Or ((Cmp <> 0) And (Cmp <> 3)) Then Exit;
  Pal := Hd + IL32(Hd);
  Bits := IL32(10);
  Stride := ((W * Bpp + 31) Div 32) * 4;
  If Not NewImage(Ix, W, H) Then Exit;
  For Y := 0 To H - 1 Do
  Begin
    If Top = 1 Then Yy := Y Else Yy := H - 1 - Y;
    A := Bits + Yy * Stride;
    If A + Stride > ImgLen Then Continue;
    For X := 0 To W - 1 Do
    Begin
      Case Bpp Of
        1 : V := (IB(A + X Shr 3) Shr (7 - (X And 7))) And 1;
        4 : V := (IB(A + X Shr 1) Shr (4 * (1 - (X And 1)))) And 15;
        8 : V := IB(A + X);
        24 : V := -1 - ((IB(A + X * 3 + 2) Shl 16) Or (IB(A + X * 3 + 1) Shl 8) Or IB(A + X * 3));
      Else
        V := -1 - ((IB(A + X * 4 + 2) Shl 16) Or (IB(A + X * 4 + 1) Shl 8) Or IB(A + X * 4));
      End;
      If V >= 0 Then V := (IB(Pal + V * PalSz + 2) Shl 16) Or (IB(Pal + V * PalSz + 1) Shl 8) Or IB(Pal + V * PalSz)
      Else V := -1 - V;
      PutPel(X, Y, V);
    End;
  End;
  DecodeBmp := True;
End;

{ --- JPEG (de base, Huffman ; sous-echantillonnage, reprises) --- }

Const
  ZigZag : Array[0..63] Of LongInt = (0, 1, 8, 16, 9, 2, 3, 10, 17, 24, 32, 25, 18, 11, 4, 5, 12, 19, 26, 33, 40, 48,
                                      41, 34, 27, 20, 13, 6, 7, 14, 21, 28, 35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15,
                                      23, 30, 37, 44, 51, 58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63);
  { cos(k pi / 16) * 4096, k = 0..8 }
  CosT : Array[0..8] Of LongInt = (4096, 4017, 3784, 3406, 2896, 2276, 1567, 799, 0);

{ cosinus de l'IDCT : C(u) cos((2x + 1) u pi / 16) * 4096 }
Procedure JInitCos;
Var X, U, K, S : LongInt;
Begin
  For X := 0 To 7 Do
    For U := 0 To 7 Do
    Begin
      K := ((2 * X + 1) * U) Mod 32;
      S := 1;
      If K > 16 Then K := 32 - K;
      If K > 8 Then
      Begin
        K := 16 - K; S := -1;
      End;
      If U = 0 Then JCos[X * 8 + U] := 2896
      Else JCos[X * 8 + U] := S * CosT[K];
    End;
End;

Function JByte : LongInt;
Begin
  If JPos < JEnd Then
  Begin
    JByte := IB(JPos);
    Inc(JPos);
  End
  Else JByte := 0;
End;

Function JBit : LongInt;
Var B : LongInt;
Begin
  If JBitCnt = 0 Then
  Begin
    B := JByte;
    If B = $FF Then
    Begin
      { octet de bourrage FF00 ; un marqueur arrete les donnees }
      If (JPos < JEnd) And (IB(JPos) = 0) Then Inc(JPos)
      Else
      Begin
        Dec(JPos);
        B := 0;
      End;
    End;
    JBitBuf := B;
    JBitCnt := 8;
  End;
  Dec(JBitCnt);
  JBit := (JBitBuf Shr JBitCnt) And 1;
End;

Function JBits(N : LongInt) : LongInt;
Var V, K : LongInt;
Begin
  V := 0;
  For K := 1 To N Do V := (V Shl 1) Or JBit;
  JBits := V;
End;

Function JExtend(V, N : LongInt) : LongInt;
Begin
  If N = 0 Then JExtend := 0
  Else If V < (1 Shl (N - 1)) Then JExtend := V - (1 Shl N) + 1
  Else JExtend := V;
End;

Function JDecode(T : LongInt) : LongInt;
Var Code, L : LongInt;
Begin
  Code := JBit;
  L := 1;
  While (L <= 16) And ((JHMax[T * 18 + L] < 0) Or (Code > JHMax[T * 18 + L])) Do
  Begin
    Code := (Code Shl 1) Or JBit;
    Inc(L);
  End;
  If L > 16 Then
  Begin
    IErr := True;
    JDecode := 0;
    Exit;
  End;
  JDecode := JHVal[T * 256 + ((JHPtr[T * 18 + L] + Code - JHMin[T * 18 + L]) And 255)];
End;

{ IDCT 8 x 8 (separable, virgule fixe) de JBlk vers JTmp (0..255) }
Procedure JIdct;
Var X, Y, U, S : LongInt;
Begin
  For Y := 0 To 7 Do
    For X := 0 To 7 Do
    Begin
      S := 0;
      For U := 0 To 7 Do
        If JBlk[Y * 8 + U] <> 0 Then S := S + JBlk[Y * 8 + U] * JCos[X * 8 + U];
      JRow[Y * 8 + X] := S Div 4096;
    End;
  For X := 0 To 7 Do
    For Y := 0 To 7 Do
    Begin
      S := 0;
      For U := 0 To 7 Do S := S + JRow[U * 8 + X] * JCos[Y * 8 + U];
      S := S Div 16384 + 128;
      If S < 0 Then S := 0 Else If S > 255 Then S := 255;
      JTmp[Y * 8 + X] := S;
    End;
End;

Procedure JBlock(C, Bx, By : LongInt);
Var K, S, R, V, Q, X, Y, Pl, W : LongInt;
Begin
  For K := 0 To 63 Do JBlk[K] := 0;
  { coefficient continu }
  S := JDecode(JCtd[C]);
  If (S < 0) Or (S > 15) Then
  Begin
    IErr := True;
    Exit;
  End;
  V := JExtend(JBits(S), S);
  JCpred[C] := JCpred[C] + V;
  Q := JCq[C] * 64;
  JBlk[0] := JCpred[C] * JQ[Q];
  { coefficients alternatifs }
  K := 1;
  While (K < 64) And Not IErr Do
  Begin
    S := JDecode(4 + JCta[C]);
    R := (S Shr 4) And 15; S := S And 15;
    If S = 0 Then
    Begin
      If R = 15 Then K := K + 16 Else Break;
    End
    Else
    Begin
      K := K + R;
      If K > 63 Then Break;
      V := JExtend(JBits(S), S);
      JBlk[ZigZag[K]] := V * JQ[Q + K];
      Inc(K);
    End;
  End;
  JIdct;
  Pl := JCplane[C]; W := JCw[C];
  For Y := 0 To 7 Do
    If By + Y < JCh2[C] Then
      For X := 0 To 7 Do
        If Bx + X < W Then WrB(Pl + (By + Y) * W + Bx + X, JTmp[Y * 8 + X]);
End;

Function DecodeJpeg(Ix : LongInt) : Boolean;
Var P, M, L, K, J, T, N, C, Code, Cnt, Mx, My, Mcx, Mcy, X, Y, Yy, Cb, Cr, R, G, B, Sx, Sy, Restart,
    W, H, Base : LongInt; Done : Boolean;
Begin
  DecodeJpeg := False;
  JInitCos;
  For K := 0 To 143 Do JHMax[K] := -1;
  W := 0; H := 0; JNComp := 0; JRst := 0;
  P := 2; Done := False;
  While (P + 4 <= ImgLen) And Not Done And Not IErr Do
  Begin
    If IB(P) <> $FF Then
    Begin
      Inc(P);
      Continue;
    End;
    M := IB(P + 1);
    If (M = $FF) Or (M = $D8) Or ((M >= $D0) And (M <= $D7)) Or (M = 1) Then
    Begin
      Inc(P);
      Continue;
    End;
    L := IB16(P + 2);
    Base := P + 4;
    Case M Of
      $DB :
        Begin
          { tables de quantification }
          K := Base;
          While K < P + 2 + L Do
          Begin
            T := IB(K) And 3;
            If (IB(K) Shr 4) = 0 Then
            Begin
              For J := 0 To 63 Do JQ[T * 64 + J] := IB(K + 1 + J);
              K := K + 65;
            End
            Else
            Begin
              For J := 0 To 63 Do JQ[T * 64 + J] := IB16(K + 1 + J * 2);
              K := K + 129;
            End;
          End;
        End;
      $C0, $C1 :
        Begin
          H := IB16(Base + 1); W := IB16(Base + 3); JNComp := IB(Base + 5);
          If (JNComp <> 1) And (JNComp <> 3) Then Exit;
          JHmx := 1; JVmx := 1;
          For C := 0 To JNComp - 1 Do
          Begin
            JCid[C] := IB(Base + 6 + C * 3);
            JCh[C] := IB(Base + 7 + C * 3) Shr 4; JCv[C] := IB(Base + 7 + C * 3) And 15;
            JCq[C] := IB(Base + 8 + C * 3) And 3;
            If (JCh[C] < 1) Or (JCh[C] > 4) Or (JCv[C] < 1) Or (JCv[C] > 4) Then Exit;
            If JCh[C] > JHmx Then JHmx := JCh[C];
            If JCv[C] > JVmx Then JVmx := JCv[C];
          End;
        End;
      $C2, $C3, $C5, $C6, $C7, $C9, $CA, $CB, $CD, $CE, $CF : Exit;   { progressif, sans perte, arithmetique }
      $C4 :
        Begin
          { tables de Huffman }
          K := Base;
          While (K < P + 2 + L) And Not IErr Do
          Begin
            T := (IB(K) And 3) + ((IB(K) Shr 4) And 1) * 4;
            N := 0;
            For J := 1 To 16 Do
            Begin
              JHBits[T * 18 + J] := IB(K + J);
              N := N + JHBits[T * 18 + J];
            End;
            If N > 256 Then Exit;
            For J := 0 To N - 1 Do JHVal[T * 256 + J] := IB(K + 17 + J);
            { codes canoniques : minimum, maximum, indice }
            Code := 0; Cnt := 0;
            For J := 1 To 16 Do
            Begin
              JHPtr[T * 18 + J] := Cnt;
              JHMin[T * 18 + J] := Code;
              Code := Code + JHBits[T * 18 + J];
              Cnt := Cnt + JHBits[T * 18 + J];
              If JHBits[T * 18 + J] > 0 Then JHMax[T * 18 + J] := Code - 1 Else JHMax[T * 18 + J] := -1;
              Code := Code Shl 1;
            End;
            K := K + 17 + N;
          End;
        End;
      $DD : JRst := IB16(Base);
      $DA :
        Begin
          { debut des donnees : composantes du balayage }
          N := IB(Base);
          For J := 0 To N - 1 Do
            For C := 0 To JNComp - 1 Do
              If JCid[C] = IB(Base + 1 + J * 2) Then
              Begin
                JCtd[C] := (IB(Base + 2 + J * 2) Shr 4) And 3;
                JCta[C] := IB(Base + 2 + J * 2) And 3;
              End;
          JPos := P + 2 + L; JEnd := ImgLen;
          Done := True;
        End;
      $D9 : Exit;
    End;
    If Not Done Then P := P + 2 + L;
  End;
  If (Not Done) Or IErr Or (W <= 0) Or (H <= 0) Or (JNComp = 0) Or (W * H > IMG_MAXPIX) Then Exit;
  { plans des composantes (taille arrondie aux MCU) }
  Mcx := (W + 8 * JHmx - 1) Div (8 * JHmx);
  Mcy := (H + 8 * JVmx - 1) Div (8 * JVmx);
  For C := 0 To JNComp - 1 Do
  Begin
    JCw[C] := Mcx * JCh[C] * 8; JCh2[C] := Mcy * JCv[C] * 8;
    JCplane[C] := ScAlloc(JCw[C] * JCh2[C]);
    If JCplane[C] = 0 Then Exit;
    MemFill(JCplane[C], JCw[C] * JCh2[C], 128);
    JCpred[C] := 0;
  End;
  JBitCnt := 0; Restart := 0;
  For My := 0 To Mcy - 1 Do
  Begin
    For Mx := 0 To Mcx - 1 Do
    Begin
      If IErr Then Break;
      If (JRst > 0) And (Restart = JRst) Then
      Begin
        { marqueur de reprise RSTn }
        JBitCnt := 0;
        While (JPos + 1 < JEnd) And Not ((IB(JPos) = $FF) And (IB(JPos + 1) >= $D0) And (IB(JPos + 1) <= $D7)) Do
          Inc(JPos);
        JPos := JPos + 2;
        For C := 0 To JNComp - 1 Do JCpred[C] := 0;
        Restart := 0;
      End;
      For C := 0 To JNComp - 1 Do
        For Sy := 0 To JCv[C] - 1 Do
          For Sx := 0 To JCh[C] - 1 Do
            If Not IErr Then JBlock(C, (Mx * JCh[C] + Sx) * 8, (My * JCv[C] + Sy) * 8);
      Inc(Restart);
    End;
    If IErr Then Break;
  End;
  { image partielle gardee si les donnees sont tronquees }
  IErr := False;
  If Not NewImage(Ix, W, H) Then Exit;
  For Y := 0 To H - 1 Do
    For X := 0 To W - 1 Do
    Begin
      Yy := RdB(JCplane[0] + ((Y * JCv[0]) Div JVmx) * JCw[0] + (X * JCh[0]) Div JHmx);
      If JNComp = 3 Then
      Begin
        Cb := RdB(JCplane[1] + ((Y * JCv[1]) Div JVmx) * JCw[1] + (X * JCh[1]) Div JHmx) - 128;
        Cr := RdB(JCplane[2] + ((Y * JCv[2]) Div JVmx) * JCw[2] + (X * JCh[2]) Div JHmx) - 128;
        R := Yy + (91881 * Cr) Div 65536;
        G := Yy - (22554 * Cb + 46802 * Cr) Div 65536;
        B := Yy + (116130 * Cb) Div 65536;
        If R < 0 Then R := 0 Else If R > 255 Then R := 255;
        If G < 0 Then G := 0 Else If G > 255 Then G := 255;
        If B < 0 Then B := 0 Else If B > 255 Then B := 255;
        PutPel(X, Y, (R Shl 16) Or (G Shl 8) Or B);
      End
      Else PutPel(X, Y, (Yy Shl 16) Or (Yy Shl 8) Or Yy);
    End;
  DecodeJpeg := True;
End;

{ decode l'image I (ImgBuf, ImgLen octets) ; format reconnu par sa
  signature }
Function DecodeImage(I : LongInt) : Boolean;
Var Ok : Boolean; Save : LongInt;
Begin
  DecodeImage := False;
  If (ImgLen < 8) Or (I < 0) Or (I >= NImgs) Then Exit;
  If ScBase = 0 Then ScratchInit;
  If ScBase = 0 Then Exit;
  ScUsed := 0; IErr := False;
  Save := ArUsed;
  Ok := False;
  If (IB(0) = $47) And (IB(1) = $49) And (IB(2) = $46) Then Ok := DecodeGif(I)
  Else If (IB(0) = $89) And (IB(1) = $50) And (IB(2) = $4E) And (IB(3) = $47) Then Ok := DecodePng(I)
  Else If (IB(0) = $FF) And (IB(1) = $D8) Then Ok := DecodeJpeg(I)
  Else If (IB(0) = $42) And (IB(1) = $4D) Then Ok := DecodeBmp(I);
  If Not Ok Then
  Begin
    { memoire de l'image rendue a l'arene }
    ArUsed := Save;
    ImBits[I] := 0; ImBmi[I] := 0; ImMask[I] := 0;
  End;
  DecodeImage := Ok;
End;

{ ==================================================================== }
{ JavaScript : interpreteur (sous-ensemble d'ECMAScript 5 et quelques   }
{ formes recentes) pour les scripts des pages, la console et le         }
{ debogueur des outils de developpement                                 }
{ ==================================================================== }
{ Le BROWSER.PAS d'origine evaluait le texte des scripts directement :
  return/break ne sortaient que du bloc courant, pas de fonctions
  anonymes ni de fermetures, setTimeout limite a une chaine et un seul
  minuteur, alert() muet.  Ici : analyse en arbre syntaxique (dans
  l'arene de la page), portees et fermetures, exceptions (try, catch,
  finally, throw), switch, do..while, for..in, fonctions flechees,
  plusieurs minuteurs, alert() et confirm() en boites de message de PM.
  Les chaines sont dans l'arene (sans limite de 255 caracteres).
  Garde-fous : budget d'operations par execution (boucle infinie ->
  erreur "script trop long"), profondeur d'appels, memoire de l'arene. }

Const
  { types de valeurs }
  JV_UNDEF = 0; JV_NULL = 1; JV_BOOL = 2; JV_NUM = 3; JV_STR = 4; JV_OBJ = 5; JV_FUN = 6; JV_NAT = 7;
  JV_NODE = 8;
  { types de noeuds de l'arbre syntaxique }
  JN_NUM = 1; JN_STR = 2; JN_IDENT = 3; JN_TRUE = 4; JN_FALSE = 5; JN_NULL = 6; JN_UNDEF = 7; JN_THIS = 8;
  JN_ARRAY = 9; JN_OBJECT = 10; JN_PROP = 11; JN_FUNC = 12; JN_MEMBER = 13; JN_INDEX = 14; JN_CALL = 15;
  JN_NEW = 16; JN_UNARY = 17; JN_BINARY = 18; JN_LOGIC = 19; JN_COND = 20; JN_ASSIGN = 21; JN_PREINC = 22;
  JN_POSTINC = 23; JN_SEQ = 24; JN_TYPEOF = 25; JN_DELETE = 26;
  JN_VAR = 40; JN_EXPR = 41; JN_IF = 42; JN_FOR = 43; JN_FORIN = 44; JN_WHILE = 45; JN_DOWHILE = 46;
  JN_RETURN = 47; JN_BREAK = 48; JN_CONTINUE = 49; JN_BLOCK = 50; JN_THROW = 51; JN_TRY = 52; JN_SWITCH = 53;
  JN_CASE = 54; JN_EMPTY = 55; JN_FUNDECL = 56; JN_DECL = 57; JN_SPREAD = 58;
  { jetons }
  JT_EOF = 0; JT_NUM = 1; JT_STR = 2; JT_ID = 3; JT_PUNC = 4; JT_TPL = 5;
  { controle }
  JC_NONE = 0; JC_BREAK = 1; JC_CONT = 2; JC_RET = 3; JC_THROW = 4;
  JS_BUDGET = 3000000;           { operations par execution }
  JS_MAXDEPTH = 120;             { appels imbriques }
  JS_MAXTIMERS = 16;
  JS_CONLINES = 200;             { lignes de la console }
  { classes d'objets }
  JO_PLAIN = 0; JO_DATE = 1; JO_ERROR = 2; JO_DOCUMENT = 10; JO_CONSOLE = 11; JO_MATH = 12; JO_JSON = 13;
  JO_NAVIGATOR = 14; JO_LOCATION = 15; JO_SCREEN = 16; JO_HISTORY = 17; JO_WINDOW = 18; JO_STYLE = 20;
  JO_EVENT = 21; JO_OBJECTCTOR = 22; JO_ARRAYCTOR = 23; JO_STRINGCTOR = 24; JO_NUMBERCTOR = 25; JO_DATECTOR = 26;
  JO_STORAGE = 27; JO_CLASSLIST = 28; JO_PROMISE = 29;
  JS_STKMAX = 16384;             { pile des arguments (valeurs) }

Type
  PJN = ^TJN;
  TJN = Record
    T, Op : LongInt;
    A, B, C, D, Next : PJN;
    N : Double;
    P, L : LongInt;              { texte (identifiant, chaine) dans l'arene }
    Line : LongInt;
  End;

  TJV = Record
    K : LongInt;
    N : Double;
    P, L : LongInt;              { chaine : adresse, longueur ; objet, fonction, noeud : pointeur }
  End;

  PJProp = ^TJProp;
  TJProp = Record
    P, L : LongInt;              { nom }
    V : TJV;
    Flags : LongInt;             { 1 : constante }
    Next : PJProp;
  End;

  PJObj = ^TJObj;
  TJObj = Record
    Props : PJProp;
    IsArr : Boolean;
    Elems, Cap, Len : LongInt;   { tableau : TJV contigus dans l'arene }
    Cls : LongInt;               { JO_* : objet, Date, Error, objets du navigateur }
    Num : Double;                { Date : millisecondes }
    Node : PNode;                { style d'un element, evenement : cible }
  End;

  PJEnv = ^TJEnv;
  TJEnv = Record
    Vars : PJProp;
    Parent : PJEnv;
    IsFunc : Boolean;            { portee de fonction (ou globale) : recoit les var }
  End;

  PJFun = ^TJFun;
  TJFun = Record
    Params, Body : PJN;
    Env : PJEnv;
    Arrow, ExprBody : Boolean;
    NP, NL : LongInt;            { nom }
    ThisV : TJV;                 { fonction flechee : this capture }
  End;

Var
  { analyse }
  JsSrc, JsLen, JsPos, JsLine : LongInt;
  JTokT, JTokP, JTokL, JTokLine : LongInt;
  JTokN : Double;
  JTokNL : Boolean;              { saut de ligne avant le jeton (insertion de ;) }
  JTokS : String;                { ponctuation }
  JsErr : Boolean; JsErrMsg : String; JsErrLine : LongInt;
  { execution }
  JsCtl : LongInt; JsRet : TJV; JsLabel : LongInt;
  JsGlobal : PJEnv; JsWindow : PJObj;
  JsSteps, JsDepth : LongInt;
  JsThis : TJV;
  JsReady : Boolean;
  { liens avec le navigateur : traites par l'interface apres l'execution }
  JsDirty : Boolean;             { DOM modifie : nouvelle mise en page }
  JsNavUrl : String;             { window.location = ... }
  JsAlertN : LongInt; JsAlerts : Array[0..7] Of String;
  JsWriteP, JsWriteL : LongInt;  { document.write en attente }
  JsTitleSet : Boolean;
  { minuteurs : code (chaine) ou fonction }
  JsTmUsed : Array[0..JS_MAXTIMERS - 1] Of Boolean;
  JsTmAt, JsTmEvery, JsTmId : Array[0..JS_MAXTIMERS - 1] Of LongInt;
  JsTmFn : Array[0..JS_MAXTIMERS - 1] Of TJV;
  JsTmNext : LongInt;
  { console : lignes (texte, genre 0 journal, 1 erreur, 2 commande, 3 resultat, 4 avertissement) }
  JsConN, JsConFirst : LongInt;
  JsCon : Array[0..JS_CONLINES - 1] Of String;
  JsConKind : Array[0..JS_CONLINES - 1] Of Byte;
  JsConGen : LongInt;            { change a chaque ajout (rafraichir la console) }
  { debogueur : scripts executes et erreurs }
  JsScriptN, JsFuncN, JsErrCount : LongInt;
  JsLastErr : String;
  JsDocCookie : String;
  { pile des arguments : TJV contigus (DosAllocMem) }
  JsStk, JsSp : LongInt;
  { exception en cours (JC_THROW) ; JsKill : arret force (budget) }
  JsExc : TJV; JsKill : Boolean; JsAbortMsg : String;
  { etat de la page fourni par l'interface }
  JsPageUrl, JsPageTitle : String;
  JsViewW, JsViewH, JsScreenW, JsScreenH : LongInt;
  JsPrevent : Boolean;           { evenement : preventDefault() / return false }
  JsRescan : Boolean;            { elements ajoutes : controles et images a recenser }
  JsHistCmd : LongInt;           { history.back() : -1, forward() : 1 }

{ ---------------- valeurs ---------------- }

Procedure JvUndef(Var V : TJV);
Begin
  V.K := JV_UNDEF; V.N := 0; V.P := 0; V.L := 0;
End;

Procedure JvNum(Var V : TJV; N : Double);
Begin
  V.K := JV_NUM; V.N := N; V.P := 0; V.L := 0;
End;

Procedure JvBool(Var V : TJV; B : Boolean);
Begin
  V.K := JV_BOOL; If B Then V.N := 1 Else V.N := 0; V.P := 0; V.L := 0;
End;

Procedure JvStrAL(Var V : TJV; A, L : LongInt);
Begin
  V.K := JV_STR; V.N := 0; V.P := A; V.L := L;
End;

{ chaine Pascal -> valeur (copiee dans l'arene) }
Procedure JvStr(Var V : TJV; S : String);
Var A : LongInt;
Begin
  A := 0;
  If Length(S) > 0 Then
  Begin
    A := ArAlloc(Length(S));
    If A <> 0 Then MemCopy(LongInt(@S[1]), A, Length(S));
  End;
  If A = 0 Then JvStrAL(V, 0, 0) Else JvStrAL(V, A, Length(S));
End;

Procedure JvObjV(Var V : TJV; O : PJObj);
Begin
  V.K := JV_OBJ; V.N := 0; V.P := LongInt(O); V.L := 0;
End;

Procedure JvNode(Var V : TJV; N : PNode);
Begin
  If N = Nil Then
  Begin
    V.K := JV_NULL; V.N := 0; V.P := 0; V.L := 0;
  End
  Else
  Begin
    V.K := JV_NODE; V.N := 0; V.P := LongInt(N); V.L := 0;
  End;
End;

Procedure JvNat(Var V : TJV; Id, Recv : LongInt);
Begin
  V.K := JV_NAT; V.N := 0; V.P := Id; V.L := Recv;
End;

{ acces aux objets d'une valeur (sans transtypage suivi de ^, que OS2PC
  n'accepte pas) }
Function JvArr(Var V : TJV) : PJObj;
Var O : PJObj;
Begin
  JvArr := Nil;
  If V.K <> JV_OBJ Then Exit;
  O := Pointer(V.P);
  If O^.IsArr Then JvArr := O;
End;

Function JvLen(Var V : TJV) : LongInt;
Var O : PJObj;
Begin
  O := JvArr(V);
  If O = Nil Then JvLen := 0 Else JvLen := O^.Len;
End;

Function JvCls(Var V : TJV) : LongInt;
Var O : PJObj;
Begin
  JvCls := -1;
  If V.K <> JV_OBJ Then Exit;
  O := Pointer(V.P);
  JvCls := O^.Cls;
End;

{ chaine de l'arene -> String (255 au plus) }
Function JsStrOf(A, L : LongInt) : String;
Begin
  JsStrOf := ArGet(A, L);
End;

Function JsSame(A1, L1, A2, L2 : LongInt) : Boolean;
Var K : LongInt;
Begin
  JsSame := False;
  If L1 <> L2 Then Exit;
  For K := 0 To L1 - 1 Do
    If RdB(A1 + K) <> RdB(A2 + K) Then Exit;
  JsSame := True;
End;

Function JsSameS(A, L : LongInt; S : String) : Boolean;
Var K : LongInt;
Begin
  JsSameS := False;
  If L <> Length(S) Then Exit;
  For K := 1 To L Do
    If RdB(A + K - 1) <> Ord(S[K]) Then Exit;
  JsSameS := True;
End;

Procedure JsError(S : String);
Begin
  If JsErr Then Exit;
  JsErr := True;
  JsErrMsg := S;
  JsErrLine := JTokLine;
End;

{ concatenation de deux chaines de l'arene }
Procedure JsConcat(Var R : TJV; A1, L1, A2, L2 : LongInt);
Var A : LongInt;
Begin
  If L1 + L2 = 0 Then
  Begin
    JvStrAL(R, 0, 0);
    Exit;
  End;
  If L1 + L2 > 4000000 Then
  Begin
    JsError('RangeError: chaine trop longue');
    JvStrAL(R, 0, 0);
    Exit;
  End;
  A := ArAlloc(L1 + L2);
  If A = 0 Then
  Begin
    JsError('Erreur : memoire de la page epuisee');
    JvStrAL(R, 0, 0);
    Exit;
  End;
  MemCopy(A1, A, L1);
  MemCopy(A2, A + L1, L2);
  JvStrAL(R, A, L1 + L2);
End;

{ ---------------- nombres ---------------- }

Function JsIsNaN(D : Double) : Boolean;
Begin
  JsIsNaN := D <> D;
End;

Function JsNaN : Double;
Var Z : Double;
Begin
  Z := 0;
  JsNaN := Z / Z;
End;

Function JsInf : Double;
Var Z : Double;
Begin
  Z := 0;
  JsInf := 1 / Z;
End;

{ partie entiere d'un reel quelconque (Trunc ne depasse pas 2^31) }
Function JsFTrunc(D : Double) : Double;
Var Hi, G : Double;
Begin
  If JsIsNaN(D) Or (D = JsInf) Or (D = -JsInf) Then
  Begin
    JsFTrunc := D;
    Exit;
  End;
  If (D < 2000000000.0) And (D > -2000000000.0) Then JsFTrunc := Trunc(D)
  Else
  Begin
    G := 1000000000;
    Hi := JsFTrunc(D / G);
    JsFTrunc := Hi * G + Trunc(D - Hi * G);
  End;
End;

Const
  JsE9 : Double = 1000000000.0;   { constante Double (pas de calcul en simple precision) }
  JsTen : Double = 10.0;

{ entier positif (exact jusqu'a 2^53) -> chiffres }
Function JsIntStr(D : Double) : String;
Var S : String; Hi, Lo : Double; K : LongInt;
Begin
  If D < JsE9 Then
  Begin
    JsIntStr := IStr(Trunc(D));
    Exit;
  End;
  Hi := JsFTrunc(D / JsE9);
  Lo := D - Hi * JsE9;
  If Lo < 0 Then Lo := 0;
  K := Trunc(Lo);
  If K > 999999999 Then K := 999999999;
  S := IStr(K);
  While Length(S) < 9 Do S := '0' + S;
  JsIntStr := JsIntStr(Hi) + S;
End;

{ nombre -> texte : entier (jusqu'a 1E21), decimales (9 au plus), ou
  notation exponentielle }
Function JsNumStr(D : Double) : String;
Var S, F : String; Neg : Boolean; E, K : LongInt; Ip, R : Double;
Begin
  If JsIsNaN(D) Then
  Begin
    JsNumStr := 'NaN';
    Exit;
  End;
  If D = JsInf Then
  Begin
    JsNumStr := 'Infinity';
    Exit;
  End;
  If D = -JsInf Then
  Begin
    JsNumStr := '-Infinity';
    Exit;
  End;
  Neg := D < 0;
  If Neg Then D := -D;
  If D = 0 Then
  Begin
    JsNumStr := '0';
    Exit;
  End;
  If (D >= 1E21) Or (D < 1E-6) Then
  Begin
    E := 0;
    While D >= JsTen Do
    Begin
      D := D / JsTen; Inc(E);
    End;
    While D < 1 Do
    Begin
      D := D * JsTen; Dec(E);
    End;
    S := JsNumStr(D);
    If E >= 0 Then S := S + 'e+' + IStr(E) Else S := S + 'e-' + IStr(-E);
    If Neg Then S := '-' + S;
    JsNumStr := S;
    Exit;
  End;
  Ip := JsFTrunc(D);
  R := D - Ip;
  S := JsIntStr(Ip);
  { decimales (9 chiffres au plus, zeros de fin retires) ; pas de
    decimales au-dela de 2^53 (le reel n'en a plus) }
  If (R > 0) And (D < 9007199254740992.0) Then
  Begin
    K := Round(R * JsE9);
    If K >= 1000000000 Then
    Begin
      S := JsIntStr(Ip + 1);
      K := 0;
    End;
    If K > 0 Then
    Begin
      F := IStr(K);
      While Length(F) < 9 Do F := '0' + F;
      While (Length(F) > 0) And (F[Length(F)] = '0') Do Delete(F, Length(F), 1);
      If F <> '' Then S := S + '.' + F;
    End;
  End;
  If Neg Then S := '-' + S;
  JsNumStr := S;
End;

{ texte -> nombre (decimal, 0x, exposant, Infinity) ; NaN si invalide }
Function JsParseNum(A, L : LongInt; Strict : Boolean) : Double;
Var I, C, E, Es : LongInt; V, F, Sc : Double; Neg, Any : Boolean;
Begin
  I := 0;
  While (I < L) And (RdB(A + I) <= 32) Do Inc(I);
  While (L > I) And (RdB(A + L - 1) <= 32) Do Dec(L);
  If I >= L Then
  Begin
    If Strict Then JsParseNum := 0 Else JsParseNum := JsNaN;
    Exit;
  End;
  Neg := False;
  If (RdB(A + I) = 45) Or (RdB(A + I) = 43) Then
  Begin
    Neg := RdB(A + I) = 45;
    Inc(I);
  End;
  V := 0; Any := False;
  If (I + 1 < L) And (RdB(A + I) = 48) And ((RdB(A + I + 1) Or $20) = Ord('x')) Then
  Begin
    I := I + 2;
    While I < L Do
    Begin
      C := RdB(A + I);
      If Chr(C) In ['0'..'9'] Then V := V * 16 + (C - 48)
      Else If Chr(C Or $20) In ['a'..'f'] Then V := V * 16 + ((C Or $20) - 87)
      Else Break;
      Any := True;
      Inc(I);
    End;
  End
  Else If JsSameS(A + I, MinI(8, L - I), 'Infinity') Then
  Begin
    V := JsInf; Any := True; I := I + 8;
  End
  Else
  Begin
    While (I < L) And (Chr(RdB(A + I)) In ['0'..'9']) Do
    Begin
      V := V * 10 + (RdB(A + I) - 48);
      Any := True;
      Inc(I);
    End;
    If (I < L) And (RdB(A + I) = 46) Then
    Begin
      Inc(I);
      Sc := 0.1;
      While (I < L) And (Chr(RdB(A + I)) In ['0'..'9']) Do
      Begin
        V := V + (RdB(A + I) - 48) * Sc;
        Sc := Sc / 10;
        Any := True;
        Inc(I);
      End;
    End;
    If Any And (I < L) And ((RdB(A + I) Or $20) = Ord('e')) Then
    Begin
      Inc(I);
      Es := 1;
      If (I < L) And ((RdB(A + I) = 45) Or (RdB(A + I) = 43)) Then
      Begin
        If RdB(A + I) = 45 Then Es := -1;
        Inc(I);
      End;
      E := 0;
      While (I < L) And (Chr(RdB(A + I)) In ['0'..'9']) And (E < 400) Do
      Begin
        E := E * 10 + (RdB(A + I) - 48);
        Inc(I);
      End;
      F := 1;
      While E > 0 Do
      Begin
        F := F * 10; Dec(E);
      End;
      If Es > 0 Then V := V * F Else V := V / F;
    End;
  End;
  If (Not Any) Or (Strict And (I < L)) Then
  Begin
    JsParseNum := JsNaN;
    Exit;
  End;
  If Neg Then V := -V;
  JsParseNum := V;
End;

{ ---------------- objets ---------------- }

Function JsNewObj : PJObj;
Var O : PJObj;
Begin
  O := Pointer(ArAlloc(SizeOf(TJObj)));
  If O = Nil Then JsError('Erreur : memoire de la page epuisee');
  JsNewObj := O;
End;

Function JsNewArr : PJObj;
Var O : PJObj;
Begin
  O := JsNewObj;
  If O <> Nil Then O^.IsArr := True;
  JsNewArr := O;
End;

Function JsElem(O : PJObj; I : LongInt) : LongInt;
Begin
  JsElem := O^.Elems + I * SizeOf(TJV);
End;

Procedure JsArrSet(O : PJObj; I : LongInt; Var V : TJV);
Var NC, NA, K : LongInt; U : TJV; Pv : ^TJV;
Begin
  If (O = Nil) Or (I < 0) Then Exit;
  If I > 1000000 Then
  Begin
    JsError('RangeError: indice de tableau trop grand');
    Exit;
  End;
  If I >= O^.Cap Then
  Begin
    NC := MaxI(8, O^.Cap * 2);
    While NC <= I Do NC := NC * 2;
    NA := ArAlloc(NC * SizeOf(TJV));
    If NA = 0 Then
    Begin
      JsError('Erreur : memoire de la page epuisee');
      Exit;
    End;
    If O^.Len > 0 Then MemCopy(O^.Elems, NA, O^.Len * SizeOf(TJV));
    O^.Elems := NA; O^.Cap := NC;
  End;
  JvUndef(U);
  For K := O^.Len To I - 1 Do
  Begin
    Pv := Pointer(JsElem(O, K));
    Pv^ := U;
  End;
  Pv := Pointer(JsElem(O, I));
  Pv^ := V;
  If I >= O^.Len Then O^.Len := I + 1;
End;

Procedure JsArrGet(O : PJObj; I : LongInt; Var V : TJV);
Var Pv : ^TJV;
Begin
  If (O = Nil) Or (I < 0) Or (I >= O^.Len) Then
  Begin
    JvUndef(V);
    Exit;
  End;
  Pv := Pointer(JsElem(O, I));
  V := Pv^;
End;

Procedure JsArrPush(O : PJObj; Var V : TJV);
Begin
  If O <> Nil Then JsArrSet(O, O^.Len, V);
End;

Function JsFindProp(O : PJObj; A, L : LongInt) : PJProp;
Var P : PJProp;
Begin
  JsFindProp := Nil;
  If O = Nil Then Exit;
  P := O^.Props;
  While P <> Nil Do
  Begin
    If JsSame(P^.P, P^.L, A, L) Then
    Begin
      JsFindProp := P;
      Exit;
    End;
    P := P^.Next;
  End;
End;

Procedure JsSetPropAL(O : PJObj; A, L : LongInt; Var V : TJV);
Var P, Q : PJProp;
Begin
  If O = Nil Then Exit;
  P := JsFindProp(O, A, L);
  If P = Nil Then
  Begin
    P := Pointer(ArAlloc(SizeOf(TJProp)));
    If P = Nil Then
    Begin
      JsError('Erreur : memoire de la page epuisee');
      Exit;
    End;
    P^.P := A; P^.L := L;
    { ajout en fin : l'ordre d'insertion est conserve (for..in) }
    If O^.Props = Nil Then O^.Props := P
    Else
    Begin
      Q := O^.Props;
      While Q^.Next <> Nil Do Q := Q^.Next;
      Q^.Next := P;
    End;
  End;
  P^.V := V;
End;

Procedure JsSetPropS(O : PJObj; S : String; Var V : TJV);
Var T : TJV;
Begin
  JvStr(T, S);
  JsSetPropAL(O, T.P, T.L, V);
End;

{ ---------------- console ---------------- }

Procedure JsConsole(S : String; Kind : LongInt);
Var K : LongInt;
Begin
  If JsConN < JS_CONLINES Then
  Begin
    K := (JsConFirst + JsConN) Mod JS_CONLINES;
    Inc(JsConN);
  End
  Else
  Begin
    K := JsConFirst;
    JsConFirst := (JsConFirst + 1) Mod JS_CONLINES;
  End;
  JsCon[K] := S;
  JsConKind[K] := Kind;
  Inc(JsConGen);
  Trace('console ' + IStr(Kind) + ' : ' + Copy(S, 1, 150));
End;

Function JsConLine(I : LongInt) : String;
Begin
  JsConLine := JsCon[(JsConFirst + I) Mod JS_CONLINES];
End;

Function JsConKindOf(I : LongInt) : LongInt;
Begin
  JsConKindOf := JsConKind[(JsConFirst + I) Mod JS_CONLINES];
End;

{ ---------------- analyse lexicale ---------------- }

Function JsCh(I : LongInt) : LongInt;
Begin
  If (I >= 0) And (I < JsLen) Then JsCh := RdB(JsSrc + I) Else JsCh := 0;
End;

Function JIsIdStart(C : LongInt) : Boolean;
Begin
  JIsIdStart := (Chr(C Or $20) In ['a'..'z']) Or (C = 95) Or (C = 36) Or (C >= 128);
End;

Function JIsIdChar(C : LongInt) : Boolean;
Begin
  JIsIdChar := JIsIdStart(C) Or (Chr(C) In ['0'..'9']);
End;

{ chaine litterale (guillemets, apostrophes, `modele` sans substitution) : texte
  decode dans l'arene ; les \uXXXX deviennent des caracteres 437 }
Procedure JLexString(Q : LongInt);
Var S, D, C, U, K, N : LongInt;
Begin
  S := JsPos + 1;
  { longueur maximale : celle du texte source }
  K := S;
  While (K < JsLen) And (JsCh(K) <> Q) Do
  Begin
    If JsCh(K) = 92 Then Inc(K);
    If (JsCh(K) = 10) And (Q <> 96) Then Break;
    Inc(K);
  End;
  D := ArAlloc(K - S + 1);
  If D = 0 Then
  Begin
    JsError('Erreur : memoire de la page epuisee');
    Exit;
  End;
  N := 0;
  K := S;
  While (K < JsLen) And (JsCh(K) <> Q) Do
  Begin
    C := JsCh(K);
    If (C = 10) And (Q <> 96) Then Break;
    If C = 10 Then Inc(JsLine);
    If C = 92 Then
    Begin
      Inc(K);
      C := JsCh(K);
      Case C Of
        110 : C := 10;
        114 : C := 13;
        116 : C := 9;
        98 : C := 8;
        102 : C := 12;
        118 : C := 11;
        48 : C := 0;
        10 : C := -1;           { continuation de ligne }
        117, 120 :
          Begin
            { \uXXXX, \u(accolade)X..., \xXX }
            If C = 120 Then U := 2 Else U := 4;
            C := 0;
            If JsCh(K + 1) = 123 Then
            Begin
              Inc(K);
              While (K + 1 < JsLen) And (JsCh(K + 1) <> 125) Do
              Begin
                Inc(K);
                C := C * 16 + HexDigit(Chr(JsCh(K)));
              End;
              Inc(K);
            End
            Else
              While (U > 0) And (K + 1 < JsLen) Do
              Begin
                Inc(K);
                C := C * 16 + HexDigit(Chr(JsCh(K)));
                Dec(U);
              End;
            C := UniToCp(C);
          End;
      End;
    End;
    If C >= 0 Then
    Begin
      WrB(D + N, C And 255);
      Inc(N);
    End;
    Inc(K);
  End;
  If JsCh(K) <> Q Then JsError('SyntaxError: chaine non terminee');
  JTokT := JT_STR; JTokP := D; JTokL := N;
  JsPos := K + 1;
End;

Procedure JNext;
Var C, C2, C3, S : LongInt; P : String;
Begin
  JTokNL := False;
  { blancs et commentaires }
  While JsPos < JsLen Do
  Begin
    C := JsCh(JsPos);
    If C = 10 Then
    Begin
      JTokNL := True; Inc(JsLine); Inc(JsPos);
    End
    Else If C <= 32 Then Inc(JsPos)
    Else If (C = 47) And (JsCh(JsPos + 1) = 47) Then
    Begin
      While (JsPos < JsLen) And (JsCh(JsPos) <> 10) Do Inc(JsPos);
    End
    Else If (C = 47) And (JsCh(JsPos + 1) = 42) Then
    Begin
      JsPos := JsPos + 2;
      While (JsPos < JsLen) And Not ((JsCh(JsPos) = 42) And (JsCh(JsPos + 1) = 47)) Do
      Begin
        If JsCh(JsPos) = 10 Then
        Begin
          JTokNL := True; Inc(JsLine);
        End;
        Inc(JsPos);
      End;
      JsPos := JsPos + 2;
    End
    Else If (C = 60) And (JsCh(JsPos + 1) = 33) And (JsCh(JsPos + 2) = 45) And (JsCh(JsPos + 3) = 45) Then
    Begin
      { <!-- au debut des vieux scripts : commentaire de ligne }
      While (JsPos < JsLen) And (JsCh(JsPos) <> 10) Do Inc(JsPos);
    End
    Else If (C = 45) And (JsCh(JsPos + 1) = 45) And (JsCh(JsPos + 2) = 62) Then
    Begin
      While (JsPos < JsLen) And (JsCh(JsPos) <> 10) Do Inc(JsPos);
    End
    Else Break;
  End;
  JTokLine := JsLine;
  If JsPos >= JsLen Then
  Begin
    JTokT := JT_EOF; JTokS := '';
    Exit;
  End;
  C := JsCh(JsPos);
  If JIsIdStart(C) Then
  Begin
    S := JsPos;
    While (JsPos < JsLen) And JIsIdChar(JsCh(JsPos)) Do Inc(JsPos);
    JTokT := JT_ID; JTokP := JsSrc + S; JTokL := JsPos - S;
    JTokS := '';
    Exit;
  End;
  If (Chr(C) In ['0'..'9']) Or ((C = 46) And (Chr(JsCh(JsPos + 1)) In ['0'..'9'])) Then
  Begin
    S := JsPos;
    If (C = 48) And ((JsCh(JsPos + 1) Or $20) = Ord('x')) Then
    Begin
      JsPos := JsPos + 2;
      While (JsPos < JsLen) And (Chr(JsCh(JsPos) Or $20) In ['0'..'9', 'a'..'f']) Do Inc(JsPos);
    End
    Else
    Begin
      While (JsPos < JsLen) And (Chr(JsCh(JsPos)) In ['0'..'9', '.']) Do Inc(JsPos);
      If (JsCh(JsPos) Or $20) = Ord('e') Then
      Begin
        Inc(JsPos);
        If (JsCh(JsPos) = 43) Or (JsCh(JsPos) = 45) Then Inc(JsPos);
        While (JsPos < JsLen) And (Chr(JsCh(JsPos)) In ['0'..'9']) Do Inc(JsPos);
      End;
    End;
    JTokT := JT_NUM;
    JTokN := JsParseNum(JsSrc + S, JsPos - S, True);
    JTokS := '';
    Exit;
  End;
  If (C = 34) Or (C = 39) Or (C = 96) Then
  Begin
    JLexString(C);
    JTokS := '';
    Exit;
  End;
  { ponctuation : la plus longue d'abord }
  C2 := JsCh(JsPos + 1); C3 := JsCh(JsPos + 2);
  P := Chr(C);
  If (C = 62) And (C2 = 62) And (C3 = 62) And (JsCh(JsPos + 3) = 61) Then P := '>>>='
  Else If ((C = 61) Or (C = 33)) And (C2 = 61) And (C3 = 61) Then P := Chr(C) + '=='
  Else If (C = 62) And (C2 = 62) And (C3 = 62) Then P := '>>>'
  Else If ((C = 60) And (C2 = 60) And (C3 = 61)) Or ((C = 62) And (C2 = 62) And (C3 = 61)) Then P := Chr(C) + Chr(C2) + '='
  Else If (C = 46) And (C2 = 46) And (C3 = 46) Then P := '...'
  Else If (C = 42) And (C2 = 42) And (C3 = 61) Then P := '**='
  Else If (C2 = 61) And (Chr(C) In ['=', '!', '<', '>', '+', '-', '*', '/', '%', '&', '|', '^']) Then P := Chr(C) + '='
  Else If ((C = 38) And (C2 = 38)) Or ((C = 124) And (C2 = 124)) Or ((C = 43) And (C2 = 43)) Or
          ((C = 45) And (C2 = 45)) Or ((C = 60) And (C2 = 60)) Or ((C = 62) And (C2 = 62)) Or
          ((C = 61) And (C2 = 62)) Or ((C = 63) And (C2 = 63)) Or ((C = 42) And (C2 = 42)) Or
          ((C = 63) And (C2 = 46) And Not (Chr(C3) In ['0'..'9'])) Then P := Chr(C) + Chr(C2);
  JsPos := JsPos + Length(P);
  JTokT := JT_PUNC; JTokS := P;
End;

Function JIs(S : String) : Boolean;
Begin
  JIs := (JTokT = JT_PUNC) And (JTokS = S);
End;

Function JIsKw(S : String) : Boolean;
Begin
  JIsKw := (JTokT = JT_ID) And JsSameS(JTokP, JTokL, S);
End;

Procedure JExpect(S : String);
Begin
  If JIs(S) Then JNext
  Else JsError('SyntaxError: "' + S + '" attendu');
End;

{ point-virgule, ou insertion automatique }
Procedure JSemi;
Begin
  If JIs(';') Then JNext
  Else If JIs('}') Or (JTokT = JT_EOF) Or JTokNL Then
  Else JsError('SyntaxError: ";" attendu');
End;

{ ---------------- analyse syntaxique (arbre dans l'arene) ---------------- }

Function JNode(T : LongInt) : PJN;
Var N : PJN;
Begin
  N := Pointer(ArAlloc(SizeOf(TJN)));
  If N = Nil Then JsError('Erreur : memoire de la page epuisee')
  Else
  Begin
    N^.T := T;
    N^.Line := JTokLine;
  End;
  JNode := N;
End;

Function JParseExpr : PJN; Forward;
Function JParseAssign : PJN; Forward;
Function JParseStatement : PJN; Forward;
Function JParseFunction(IsDecl : Boolean) : PJN; Forward;

{ liste de parametres "(a, b, c)" ; les valeurs par defaut et ...reste
  sont acceptees (valeur par defaut dans B, reste : Op = 1) }
Function JParseParams : PJN;
Var First, Last, P : PJN;
Begin
  First := Nil; Last := Nil;
  JExpect('(');
  While Not JIs(')') And (JTokT <> JT_EOF) And Not JsErr Do
  Begin
    P := JNode(JN_IDENT);
    If P = Nil Then Break;
    If JIs('...') Then
    Begin
      P^.Op := 1;
      JNext;
    End;
    If JTokT <> JT_ID Then
    Begin
      JsError('SyntaxError: nom de parametre attendu');
      Break;
    End;
    P^.P := JTokP; P^.L := JTokL;
    JNext;
    If JIs('=') Then
    Begin
      JNext;
      P^.B := JParseAssign;
    End;
    If First = Nil Then First := P Else Last^.Next := P;
    Last := P;
    If JIs(',') Then JNext Else Break;
  End;
  JExpect(')');
  JParseParams := First;
End;

{ corps entre accolades : suite d'instructions (JN_BLOCK) }
Function JParseBlock : PJN;
Var B, Last, S : PJN;
Begin
  B := JNode(JN_BLOCK);
  JExpect('{');
  Last := Nil;
  While Not JIs('}') And (JTokT <> JT_EOF) And Not JsErr Do
  Begin
    S := JParseStatement;
    If S = Nil Then Break;
    If B <> Nil Then
    Begin
      If Last = Nil Then B^.A := S Else Last^.Next := S;
      Last := S;
      { portee propre seulement si le bloc declare let, const ou function }
      If (S^.T = JN_FUNDECL) Or ((S^.T = JN_VAR) And (S^.Op <> 0)) Then B^.Op := 1;
    End;
  End;
  JExpect('}');
  JParseBlock := B;
End;

{ function [nom](params) puis le corps entre accolades }
Function JParseFunction(IsDecl : Boolean) : PJN;
Var F : PJN;
Begin
  If IsDecl Then F := JNode(JN_FUNDECL) Else F := JNode(JN_FUNC);
  JNext;                                   { "function" }
  If JIs('*') Then JNext;                  { generateur : traite comme une fonction }
  If F = Nil Then
  Begin
    JParseFunction := Nil;
    Exit;
  End;
  If JTokT = JT_ID Then
  Begin
    F^.P := JTokP; F^.L := JTokL;
    JNext;
  End
  Else If IsDecl Then JsError('SyntaxError: nom de fonction attendu');
  F^.A := JParseParams;
  F^.B := JParseBlock;
  Inc(JsFuncN);
  JParseFunction := F;
End;

{ fonction flechee a partir de la liste de parametres deja lue }
Function JParseArrowBody(Params : PJN) : PJN;
Var F : PJN;
Begin
  F := JNode(JN_FUNC);
  If F = Nil Then
  Begin
    JParseArrowBody := Nil;
    Exit;
  End;
  F^.Op := 1;                              { flechee }
  F^.A := Params;
  If JIs('{') Then F^.B := JParseBlock
  Else
  Begin
    F^.C := JParseAssign;                  { corps expression }
    F^.Op := 2;
  End;
  Inc(JsFuncN);
  JParseArrowBody := F;
End;

{ "(" deja vu : fonction flechee "(a, b) =>" ou expression entre parentheses }
Function JTryArrow : PJN;
Var K, Dep, C : LongInt; Params : PJN;
Begin
  JTryArrow := Nil;
  { "(" est le jeton courant : recherche de la parenthese fermante (en
    sautant les chaines) puis de "=>", sans analyser }
  K := JsPos; Dep := 1;
  While (K < JsLen) And (Dep > 0) Do
  Begin
    C := JsCh(K);
    If (C = 34) Or (C = 39) Or (C = 96) Then
    Begin
      Inc(K);
      While (K < JsLen) And (JsCh(K) <> C) Do
      Begin
        If JsCh(K) = 92 Then Inc(K);
        Inc(K);
      End;
    End
    Else If C = 40 Then Inc(Dep)
    Else If C = 41 Then Dec(Dep);
    Inc(K);
  End;
  While (K < JsLen) And (JsCh(K) <= 32) Do Inc(K);
  If Not ((JsCh(K) = 61) And (JsCh(K + 1) = 62)) Then Exit;
  Params := JParseParams;
  If JIs('=>') Then JNext Else JsError('SyntaxError: "=>" attendu');
  JTryArrow := JParseArrowBody(Params);
End;

Function JParsePrimary : PJN;
Var N, Last, E, Pn : PJN;
Begin
  N := Nil;
  If JsErr Then
  Begin
    JParsePrimary := Nil;
    Exit;
  End;
  Case JTokT Of
    JT_NUM :
      Begin
        N := JNode(JN_NUM);
        If N <> Nil Then N^.N := JTokN;
        JNext;
      End;
    JT_STR :
      Begin
        N := JNode(JN_STR);
        If N <> Nil Then
        Begin
          N^.P := JTokP; N^.L := JTokL;
        End;
        JNext;
      End;
    JT_ID :
      Begin
        If JIsKw('function') Then N := JParseFunction(False)
        Else If JIsKw('true') Then
        Begin
          N := JNode(JN_TRUE); JNext;
        End
        Else If JIsKw('false') Then
        Begin
          N := JNode(JN_FALSE); JNext;
        End
        Else If JIsKw('null') Then
        Begin
          N := JNode(JN_NULL); JNext;
        End
        Else If JIsKw('undefined') Then
        Begin
          N := JNode(JN_UNDEF); JNext;
        End
        Else If JIsKw('this') Then
        Begin
          N := JNode(JN_THIS); JNext;
        End
        Else
        Begin
          N := JNode(JN_IDENT);
          If N <> Nil Then
          Begin
            N^.P := JTokP; N^.L := JTokL;
          End;
          JNext;
          { x => ... }
          If JIs('=>') And (N <> Nil) Then
          Begin
            JNext;
            N := JParseArrowBody(N);
          End;
        End;
      End;
    JT_PUNC :
      If JIs('(') Then
      Begin
        N := JTryArrow;
        If (N = Nil) And Not JsErr Then
        Begin
          JNext;
          N := JParseExpr;
          JExpect(')');
        End;
      End
      Else If JIs('[') Then
      Begin
        N := JNode(JN_ARRAY);
        JNext;
        Last := Nil;
        While Not JIs(']') And (JTokT <> JT_EOF) And Not JsErr Do
        Begin
          If JIs(',') Then E := JNode(JN_UNDEF)
          Else If JIs('...') Then
          Begin
            JNext;
            E := JNode(JN_SPREAD);
            If E <> Nil Then E^.A := JParseAssign;
          End
          Else E := JParseAssign;
          If (N <> Nil) And (E <> Nil) Then
          Begin
            If Last = Nil Then N^.A := E Else Last^.Next := E;
            Last := E;
          End;
          If JIs(',') Then JNext Else Break;
        End;
        JExpect(']');
      End
      Else If JIs('{') Then
      Begin
        N := JNode(JN_OBJECT);
        JNext;
        Last := Nil;
        While Not JIs('}') And (JTokT <> JT_EOF) And Not JsErr Do
        Begin
          Pn := JNode(JN_PROP);
          If Pn = Nil Then Break;
          If (JTokT = JT_ID) Or (JTokT = JT_STR) Then
          Begin
            Pn^.P := JTokP; Pn^.L := JTokL;
          End
          Else If JTokT = JT_NUM Then
          Begin
            E := JNode(JN_STR);
            JvStr(JsRet, JsNumStr(JTokN));
            Pn^.P := JsRet.P; Pn^.L := JsRet.L;
          End
          Else
          Begin
            JsError('SyntaxError: nom de propriete attendu');
            Break;
          End;
          JNext;
          If JIs(':') Then
          Begin
            JNext;
            Pn^.A := JParseAssign;
          End
          Else If JIs('(') Then
          Begin
            { methode abregee "nom(params)" suivie du corps }
            E := JNode(JN_FUNC);
            If E <> Nil Then
            Begin
              E^.P := Pn^.P; E^.L := Pn^.L;
              E^.A := JParseParams;
              E^.B := JParseBlock;
            End;
            Pn^.A := E;
          End
          Else
          Begin
            { forme abregee : objet "a, b" (variables du meme nom) }
            E := JNode(JN_IDENT);
            If E <> Nil Then
            Begin
              E^.P := Pn^.P; E^.L := Pn^.L;
            End;
            Pn^.A := E;
          End;
          If N <> Nil Then
          Begin
            If Last = Nil Then N^.A := Pn Else Last^.Next := Pn;
            Last := Pn;
          End;
          If JIs(',') Then JNext Else Break;
        End;
        JExpect('}');
      End
      Else JsError('SyntaxError: jeton inattendu "' + JTokS + '"');
  Else
    JsError('SyntaxError: fin du script inattendue');
  End;
  JParsePrimary := N;
End;

{ arguments d'appel "(a, b)" -> liste }
Function JParseArgs : PJN;
Var First, Last, E : PJN;
Begin
  First := Nil; Last := Nil;
  JExpect('(');
  While Not JIs(')') And (JTokT <> JT_EOF) And Not JsErr Do
  Begin
    If JIs('...') Then
    Begin
      JNext;
      E := JNode(JN_SPREAD);
      If E <> Nil Then E^.A := JParseAssign;
    End
    Else E := JParseAssign;
    If E = Nil Then Break;
    If First = Nil Then First := E Else Last^.Next := E;
    Last := E;
    If JIs(',') Then JNext Else Break;
  End;
  JExpect(')');
  JParseArgs := First;
End;

Function JParsePostfixChain(N : PJN) : PJN;
Var M : PJN;
Begin
  While Not JsErr Do
  Begin
    If JIs('.') Or JIs('?.') Then
    Begin
      JNext;
      M := JNode(JN_MEMBER);
      If M = Nil Then Break;
      M^.A := N;
      If JTokT <> JT_ID Then
      Begin
        JsError('SyntaxError: nom de propriete attendu');
        Break;
      End;
      M^.P := JTokP; M^.L := JTokL;
      JNext;
      N := M;
    End
    Else If JIs('[') Then
    Begin
      JNext;
      M := JNode(JN_INDEX);
      If M = Nil Then Break;
      M^.A := N;
      M^.B := JParseExpr;
      JExpect(']');
      N := M;
    End
    Else If JIs('(') Then
    Begin
      M := JNode(JN_CALL);
      If M = Nil Then Break;
      M^.A := N;
      M^.B := JParseArgs;
      N := M;
    End
    Else Break;
  End;
  JParsePostfixChain := N;
End;

Function JParseUnary : PJN; Forward;

Function JParseNew : PJN;
Var N, C : PJN;
Begin
  JNext;                                   { "new" }
  N := JNode(JN_NEW);
  C := JParsePrimary;
  { membres sans appel : new a.b.C(...) }
  While (C <> Nil) And JIs('.') And Not JsErr Do
  Begin
    JNext;
    If N = Nil Then Break;
    If JTokT <> JT_ID Then Break;
    N^.D := JNode(JN_MEMBER);
    N^.D^.A := C; N^.D^.P := JTokP; N^.D^.L := JTokL;
    C := N^.D;
    JNext;
  End;
  If N <> Nil Then
  Begin
    N^.A := C;
    If JIs('(') Then N^.B := JParseArgs;
  End;
  JParseNew := JParsePostfixChain(N);
End;

Function JParsePostfix : PJN;
Var N, M : PJN;
Begin
  If JIsKw('new') Then N := JParseNew
  Else N := JParsePostfixChain(JParsePrimary);
  If (JIs('++') Or JIs('--')) And Not JTokNL Then
  Begin
    M := JNode(JN_POSTINC);
    If M <> Nil Then
    Begin
      M^.A := N;
      If JIs('++') Then M^.Op := 1 Else M^.Op := -1;
    End;
    JNext;
    N := M;
  End;
  JParsePostfix := N;
End;

Function JParseUnary : PJN;
Var N : PJN; Op : String;
Begin
  If StackLow Then JsError('SyntaxError: expression trop imbriqu' + Chr(130) + 'e');
  If JsErr Then
  Begin
    JParseUnary := Nil;
    Exit;
  End;
  If JIs('!') Or JIs('-') Or JIs('+') Or JIs('~') Then
  Begin
    Op := JTokS;
    JNext;
    N := JNode(JN_UNARY);
    If N <> Nil Then
    Begin
      N^.Op := Ord(Op[1]);
      N^.A := JParseUnary;
    End;
  End
  Else If JIs('++') Or JIs('--') Then
  Begin
    N := JNode(JN_PREINC);
    If N <> Nil Then
      If JIs('++') Then N^.Op := 1 Else N^.Op := -1;
    JNext;
    If N <> Nil Then N^.A := JParseUnary;
  End
  Else If JIsKw('typeof') Then
  Begin
    JNext;
    N := JNode(JN_TYPEOF);
    If N <> Nil Then N^.A := JParseUnary;
  End
  Else If JIsKw('void') Then
  Begin
    JNext;
    N := JNode(JN_UNARY);
    If N <> Nil Then
    Begin
      N^.Op := Ord('v');
      N^.A := JParseUnary;
    End;
  End
  Else If JIsKw('delete') Then
  Begin
    JNext;
    N := JNode(JN_DELETE);
    If N <> Nil Then N^.A := JParseUnary;
  End
  Else N := JParsePostfix;
  JParseUnary := N;
End;

{ priorite des operateurs binaires (0 : pas un operateur binaire) }
Function JBinPrec : LongInt;
Var S : String;
Begin
  JBinPrec := 0;
  If JTokT = JT_ID Then
  Begin
    If JIsKw('instanceof') Or JIsKw('in') Then JBinPrec := 7;
    Exit;
  End;
  If JTokT <> JT_PUNC Then Exit;
  S := JTokS;
  If S = '??' Then JBinPrec := 1
  Else If S = '||' Then JBinPrec := 1
  Else If S = '&&' Then JBinPrec := 2
  Else If S = '|' Then JBinPrec := 3
  Else If S = '^' Then JBinPrec := 4
  Else If S = '&' Then JBinPrec := 5
  Else If (S = '==') Or (S = '!=') Or (S = '===') Or (S = '!==') Then JBinPrec := 6
  Else If (S = '<') Or (S = '>') Or (S = '<=') Or (S = '>=') Then JBinPrec := 7
  Else If (S = '<<') Or (S = '>>') Or (S = '>>>') Then JBinPrec := 8
  Else If (S = '+') Or (S = '-') Then JBinPrec := 9
  Else If (S = '*') Or (S = '/') Or (S = '%') Then JBinPrec := 10
  Else If S = '**' Then JBinPrec := 11;
End;

{ code d'operateur : 1..n }
Function JOpCode(S : String) : LongInt;
Begin
  If S = '+' Then JOpCode := 1 Else If S = '-' Then JOpCode := 2 Else If S = '*' Then JOpCode := 3
  Else If S = '/' Then JOpCode := 4 Else If S = '%' Then JOpCode := 5 Else If S = '<' Then JOpCode := 6
  Else If S = '>' Then JOpCode := 7 Else If S = '<=' Then JOpCode := 8 Else If S = '>=' Then JOpCode := 9
  Else If S = '==' Then JOpCode := 10 Else If S = '!=' Then JOpCode := 11 Else If S = '===' Then JOpCode := 12
  Else If S = '!==' Then JOpCode := 13 Else If S = '&' Then JOpCode := 14 Else If S = '|' Then JOpCode := 15
  Else If S = '^' Then JOpCode := 16 Else If S = '<<' Then JOpCode := 17 Else If S = '>>' Then JOpCode := 18
  Else If S = '>>>' Then JOpCode := 19 Else If S = '**' Then JOpCode := 20 Else If S = 'instanceof' Then JOpCode := 21
  Else If S = 'in' Then JOpCode := 22 Else If S = '&&' Then JOpCode := 30 Else If S = '||' Then JOpCode := 31
  Else If S = '??' Then JOpCode := 32 Else JOpCode := 0;
End;

Function JParseBinary(MinPrec : LongInt) : PJN;
Var L, R, N : PJN; P, Op : LongInt; S : String;
Begin
  L := JParseUnary;
  While Not JsErr Do
  Begin
    P := JBinPrec;
    If (P = 0) Or (P < MinPrec) Then Break;
    If JTokT = JT_ID Then S := JsStrOf(JTokP, JTokL) Else S := JTokS;
    Op := JOpCode(S);
    JNext;
    If Op = 20 Then R := JParseBinary(P) Else R := JParseBinary(P + 1);
    If Op >= 30 Then N := JNode(JN_LOGIC) Else N := JNode(JN_BINARY);
    If N = Nil Then Break;
    N^.Op := Op; N^.A := L; N^.B := R;
    L := N;
  End;
  JParseBinary := L;
End;

Function JParseCond : PJN;
Var C, N : PJN;
Begin
  C := JParseBinary(1);
  If JIs('?') And Not JsErr Then
  Begin
    JNext;
    N := JNode(JN_COND);
    If N <> Nil Then
    Begin
      N^.A := C;
      N^.B := JParseAssign;
      JExpect(':');
      N^.C := JParseAssign;
    End;
    C := N;
  End;
  JParseCond := C;
End;

Function JParseAssign : PJN;
Var L, N : PJN; S : String;
Begin
  L := JParseCond;
  If (JTokT = JT_PUNC) And Not JsErr Then
  Begin
    S := JTokS;
    If (S = '=') Or (S = '+=') Or (S = '-=') Or (S = '*=') Or (S = '/=') Or (S = '%=') Or (S = '&=') Or
       (S = '|=') Or (S = '^=') Or (S = '<<=') Or (S = '>>=') Or (S = '>>>=') Or (S = '**=') Then
    Begin
      If (L = Nil) Or Not (L^.T In [JN_IDENT, JN_MEMBER, JN_INDEX]) Then
      Begin
        JsError('SyntaxError: affectation invalide');
        JParseAssign := L;
        Exit;
      End;
      JNext;
      N := JNode(JN_ASSIGN);
      If N <> Nil Then
      Begin
        N^.A := L;
        If S = '=' Then N^.Op := 0 Else N^.Op := JOpCode(Copy(S, 1, Length(S) - 1));
        N^.B := JParseAssign;
      End;
      L := N;
    End;
  End;
  JParseAssign := L;
End;

Function JParseExpr : PJN;
Var L, N : PJN;
Begin
  L := JParseAssign;
  While JIs(',') And Not JsErr Do
  Begin
    JNext;
    N := JNode(JN_SEQ);
    If N = Nil Then Break;
    N^.A := L;
    N^.B := JParseAssign;
    L := N;
  End;
  JParseExpr := L;
End;

{ var/let/const a = 1, b ; Op : 0 var, 1 let, 2 const }
Function JParseVarDecl(InFor : Boolean) : PJN;
Var V, D, Last : PJN; Kind : LongInt;
Begin
  If JIsKw('const') Then Kind := 2 Else If JIsKw('let') Then Kind := 1 Else Kind := 0;
  JNext;
  V := JNode(JN_VAR);
  If V <> Nil Then V^.Op := Kind;
  Last := Nil;
  While Not JsErr Do
  Begin
    If JTokT <> JT_ID Then
    Begin
      JsError('SyntaxError: nom de variable attendu');
      Break;
    End;
    D := JNode(JN_DECL);
    If D = Nil Then Break;
    D^.P := JTokP; D^.L := JTokL;
    JNext;
    If JIs('=') Then
    Begin
      JNext;
      D^.A := JParseAssign;
    End;
    If V <> Nil Then
    Begin
      If Last = Nil Then V^.A := D Else Last^.Next := D;
      Last := D;
    End;
    If JIs(',') Then JNext Else Break;
  End;
  JParseVarDecl := V;
End;

Function JParseStatement : PJN;
Var N, E, Last, C : PJN;
Begin
  N := Nil;
  If StackLow Then JsError('SyntaxError: instructions trop imbriqu' + Chr(130) + 'es');
  If JsErr Then
  Begin
    JParseStatement := Nil;
    Exit;
  End;
  Inc(JsSteps);
  If JIs('{') Then N := JParseBlock
  Else If JIs(';') Then
  Begin
    N := JNode(JN_EMPTY);
    JNext;
  End
  Else If JIsKw('var') Or JIsKw('let') Or JIsKw('const') Then
  Begin
    N := JParseVarDecl(False);
    JSemi;
  End
  Else If JIsKw('function') Then N := JParseFunction(True)
  Else If JIsKw('if') Then
  Begin
    JNext;
    N := JNode(JN_IF);
    JExpect('(');
    If N <> Nil Then N^.A := JParseExpr;
    JExpect(')');
    If N <> Nil Then N^.B := JParseStatement;
    If JIsKw('else') Then
    Begin
      JNext;
      If N <> Nil Then N^.C := JParseStatement;
    End;
  End
  Else If JIsKw('while') Then
  Begin
    JNext;
    N := JNode(JN_WHILE);
    JExpect('(');
    If N <> Nil Then N^.A := JParseExpr;
    JExpect(')');
    If N <> Nil Then N^.B := JParseStatement;
  End
  Else If JIsKw('do') Then
  Begin
    JNext;
    N := JNode(JN_DOWHILE);
    If N <> Nil Then N^.B := JParseStatement;
    If JIsKw('while') Then JNext Else JsError('SyntaxError: "while" attendu');
    JExpect('(');
    If N <> Nil Then N^.A := JParseExpr;
    JExpect(')');
    If JIs(';') Then JNext;
  End
  Else If JIsKw('for') Then
  Begin
    JNext;
    JExpect('(');
    E := Nil;
    If JIsKw('var') Or JIsKw('let') Or JIsKw('const') Then E := JParseVarDecl(True)
    Else If Not JIs(';') Then E := JParseExpr;
    If JIsKw('in') Or JIsKw('of') Then
    Begin
      N := JNode(JN_FORIN);
      If N <> Nil Then
      Begin
        If JIsKw('of') Then N^.Op := 1;
        N^.A := E;
      End;
      JNext;
      If N <> Nil Then N^.B := JParseExpr;
      JExpect(')');
      If N <> Nil Then N^.C := JParseStatement;
    End
    Else
    Begin
      N := JNode(JN_FOR);
      If N <> Nil Then N^.A := E;
      JExpect(';');
      If (N <> Nil) And Not JIs(';') Then N^.B := JParseExpr;
      JExpect(';');
      If (N <> Nil) And Not JIs(')') Then N^.C := JParseExpr;
      JExpect(')');
      If N <> Nil Then N^.D := JParseStatement;
    End;
  End
  Else If JIsKw('return') Then
  Begin
    JNext;
    N := JNode(JN_RETURN);
    If Not JIs(';') And Not JIs('}') And (JTokT <> JT_EOF) And Not JTokNL Then
      If N <> Nil Then N^.A := JParseExpr;
    JSemi;
  End
  Else If JIsKw('break') Or JIsKw('continue') Then
  Begin
    If JIsKw('break') Then N := JNode(JN_BREAK) Else N := JNode(JN_CONTINUE);
    JNext;
    If (JTokT = JT_ID) And Not JTokNL Then JNext;       { etiquette ignoree }
    JSemi;
  End
  Else If JIsKw('throw') Then
  Begin
    JNext;
    N := JNode(JN_THROW);
    If N <> Nil Then N^.A := JParseExpr;
    JSemi;
  End
  Else If JIsKw('try') Then
  Begin
    JNext;
    N := JNode(JN_TRY);
    If N <> Nil Then N^.A := JParseBlock;
    If JIsKw('catch') Then
    Begin
      JNext;
      If JIs('(') Then
      Begin
        JNext;
        If (JTokT = JT_ID) And (N <> Nil) Then
        Begin
          N^.P := JTokP; N^.L := JTokL;
          JNext;
        End;
        JExpect(')');
      End;
      If N <> Nil Then N^.B := JParseBlock;
    End;
    If JIsKw('finally') Then
    Begin
      JNext;
      If N <> Nil Then N^.C := JParseBlock;
    End;
  End
  Else If JIsKw('switch') Then
  Begin
    JNext;
    N := JNode(JN_SWITCH);
    JExpect('(');
    If N <> Nil Then N^.A := JParseExpr;
    JExpect(')');
    JExpect('{');
    Last := Nil;
    While Not JIs('}') And (JTokT <> JT_EOF) And Not JsErr Do
    Begin
      C := JNode(JN_CASE);
      If C = Nil Then Break;
      If JIsKw('case') Then
      Begin
        JNext;
        C^.A := JParseExpr;
      End
      Else If JIsKw('default') Then
      Begin
        JNext;
        C^.Op := 1;
      End
      Else
      Begin
        JsError('SyntaxError: "case" attendu');
        Break;
      End;
      JExpect(':');
      E := Nil;
      While Not JIs('}') And Not JIsKw('case') And Not JIsKw('default') And (JTokT <> JT_EOF) And Not JsErr Do
      Begin
        If E = Nil Then
        Begin
          C^.B := JParseStatement;
          E := C^.B;
        End
        Else
        Begin
          E^.Next := JParseStatement;
          If E^.Next <> Nil Then E := E^.Next;
        End;
      End;
      If N <> Nil Then
      Begin
        If Last = Nil Then N^.B := C Else Last^.Next := C;
        Last := C;
      End;
    End;
    JExpect('}');
  End
  Else
  Begin
    { etiquette "nom:" ignoree }
    If (JTokT = JT_ID) And (JsCh(JsPos) = 58) And Not JIsKw('default') Then
    Begin
      JNext; JNext;
      JParseStatement := JParseStatement;
      Exit;
    End;
    N := JNode(JN_EXPR);
    If N <> Nil Then N^.A := JParseExpr;
    JSemi;
  End;
  If JsErr Then N := Nil;
  JParseStatement := N;
End;

{ programme complet : liste d'instructions (JN_BLOCK) ; Nil si erreur }
Function JParseProgram(A, L, Line0 : LongInt) : PJN;
Var B, Last, S : PJN;
Begin
  JsSrc := A; JsLen := L; JsPos := 0; JsLine := Line0;
  JsErr := False; JsErrMsg := '';
  JNext;
  B := JNode(JN_BLOCK);
  Last := Nil;
  While (JTokT <> JT_EOF) And Not JsErr Do
  Begin
    S := JParseStatement;
    If S = Nil Then Break;
    If B <> Nil Then
    Begin
      If Last = Nil Then B^.A := S Else Last^.Next := S;
      Last := S;
    End;
  End;
  If JsErr Then B := Nil;
  JParseProgram := B;
End;

{ ---------------- execution ---------------- }

Procedure JsEval(N : PJN; Var R : TJV); Forward;
Procedure JsExec(N : PJN); Forward;
Procedure JsCallValue(Var F, ThisV : TJV; Argc : LongInt; Var R : TJV); Forward;
{ objets natifs et DOM (partie suivante) }
Procedure JsGetMember(Var O : TJV; A, L : LongInt; Var R : TJV); Forward;
Procedure JsSetMember(Var O : TJV; A, L : LongInt; Var V : TJV); Forward;
Procedure JsCallMethod(Var O : TJV; A, L, Argc : LongInt; Var R : TJV); Forward;
Procedure JsCallNative(Id : String; Var ThisV : TJV; Argc : LongInt; Var R : TJV); Forward;
Function JsNodeText(N : PNode) : String; Forward;

{ arguments : JsSp - Argc .. JsSp - 1 sur la pile des valeurs }
Function JsArgAdr(Argc, I : LongInt) : LongInt;
Begin
  JsArgAdr := JsStk + (JsSp - Argc + I) * SizeOf(TJV);
End;

Procedure JsArg(Argc, I : LongInt; Var V : TJV);
Var Pv : ^TJV;
Begin
  If (I < 0) Or (I >= Argc) Then
  Begin
    JvUndef(V);
    Exit;
  End;
  Pv := Pointer(JsArgAdr(Argc, I));
  V := Pv^;
End;

Function JsPush(Var V : TJV) : Boolean;
Var Pv : ^TJV;
Begin
  JsPush := False;
  If (JsStk = 0) Or (JsSp >= JS_STKMAX) Then Exit;
  Pv := Pointer(JsStk + JsSp * SizeOf(TJV));
  Pv^ := V;
  Inc(JsSp);
  JsPush := True;
End;

{ exception (TypeError, ReferenceError...) : capturable par try/catch }
Procedure JsThrowMsg(S : String);
Var O : PJObj; M : TJV;
Begin
  If JsCtl = JC_THROW Then Exit;
  O := JsNewObj;
  If O <> Nil Then
  Begin
    O^.Cls := JO_ERROR;
    If (Pos(':', S) > 0) And (Pos(':', S) < 16) Then
    Begin
      JvStr(M, Copy(S, Pos(':', S) + 2, 255));
      JsSetPropS(O, 'message', M);
      JvStr(M, Copy(S, 1, Pos(':', S) - 1));
    End
    Else
    Begin
      JvStr(M, S);
      JsSetPropS(O, 'message', M);
      JvStr(M, 'Error');
    End;
    JsSetPropS(O, 'name', M);
    JvObjV(JsExc, O);
  End
  Else JvStr(JsExc, S);
  JsCtl := JC_THROW;
End;

{ arret force (budget, memoire) : rien ne le capture }
Procedure JsAbort(S : String);
Begin
  JsAbortMsg := S;
  JsKill := True;
  JsThrowMsg(S);
  JsCtl := JC_THROW;
End;

Function JsStep : Boolean;
Begin
  Inc(JsSteps);
  If (JsSteps > JS_BUDGET) And Not JsKill Then
    JsAbort('Erreur : script trop long (plus de ' + IStr(JS_BUDGET) + ' operations), arrete');
  If ArFull And Not JsKill Then JsAbort('Erreur : memoire de la page epuisee');
  If StackLow And Not JsKill Then JsAbort('InternalError: too much recursion');
  JsStep := Not JsKill;
End;

{ ---------------- conversions ---------------- }

Function JsToBool(Var V : TJV) : Boolean;
Begin
  Case V.K Of
    JV_UNDEF, JV_NULL : JsToBool := False;
    JV_BOOL : JsToBool := V.N <> 0;
    JV_NUM : JsToBool := (V.N <> 0) And Not JsIsNaN(V.N);
    JV_STR : JsToBool := V.L > 0;
  Else
    JsToBool := True;
  End;
End;

Procedure JsToStrV(Var V : TJV; Var R : TJV); Forward;

Function JsToNum(Var V : TJV) : Double;
Var T : TJV; O : PJObj;
Begin
  Case V.K Of
    JV_UNDEF : JsToNum := JsNaN;
    JV_NULL : JsToNum := 0;
    JV_BOOL, JV_NUM : JsToNum := V.N;
    JV_STR : JsToNum := JsParseNum(V.P, V.L, True);
    JV_OBJ :
      Begin
        O := Pointer(V.P);
        If O^.Cls = JO_DATE Then JsToNum := O^.Num
        Else If O^.IsArr And (O^.Len <= 1) Then
        Begin
          If O^.Len = 0 Then JsToNum := 0
          Else
          Begin
            JsArrGet(O, 0, T);
            JsToNum := JsToNum(T);
          End;
        End
        Else JsToNum := JsNaN;
      End;
  Else
    JsToNum := JsNaN;
  End;
End;

Function JsToInt(Var V : TJV) : LongInt;
Var D : Double;
Begin
  D := JsToNum(V);
  If JsIsNaN(D) Or (D > 2147483647.0) Or (D < -2147483648.0) Then
  Begin
    { modulo 2^32 pour les operations binaires }
    If JsIsNaN(D) Or (D = JsInf) Or (D = -JsInf) Then JsToInt := 0
    Else
    Begin
      While D > 2147483647.0 Do D := D - 4294967296.0;
      While D < -2147483648.0 Do D := D + 4294967296.0;
      JsToInt := Trunc(D);
    End;
  End
  Else JsToInt := Trunc(D);
End;

{ chaine d'un tableau : elements separes par Sep }
Procedure JsJoin(O : PJObj; Sep : String; Var R : TJV);
Var K : LongInt; E, S, Acc, SepV : TJV;
Begin
  JvStrAL(Acc, 0, 0);
  JvStr(SepV, Sep);
  For K := 0 To O^.Len - 1 Do
  Begin
    If K > 0 Then JsConcat(Acc, Acc.P, Acc.L, SepV.P, SepV.L);
    JsArrGet(O, K, E);
    If (E.K <> JV_UNDEF) And (E.K <> JV_NULL) Then
    Begin
      JsToStrV(E, S);
      JsConcat(Acc, Acc.P, Acc.L, S.P, S.L);
    End;
    If JsKill Or JsErr Then Break;
  End;
  R := Acc;
End;

Procedure JsToStrV(Var V : TJV; Var R : TJV);
Var O : PJObj; M : TJV; P : PJProp; N : PNode;
Begin
  Case V.K Of
    JV_UNDEF : JvStr(R, 'undefined');
    JV_NULL : JvStr(R, 'null');
    JV_BOOL : If V.N <> 0 Then JvStr(R, 'true') Else JvStr(R, 'false');
    JV_NUM : JvStr(R, JsNumStr(V.N));
    JV_STR : R := V;
    JV_OBJ :
      Begin
        O := Pointer(V.P);
        If O^.IsArr Then JsJoin(O, ',', R)
        Else If O^.Cls = JO_ERROR Then
        Begin
          { "nom: message" }
          JvStr(M, 'name');
          P := JsFindProp(O, M.P, M.L);
          If P <> Nil Then JsToStrV(P^.V, R) Else JvStr(R, 'Error');
          JvStr(M, 'message');
          P := JsFindProp(O, M.P, M.L);
          If P <> Nil Then
          Begin
            JvStr(M, ': ');
            JsConcat(R, R.P, R.L, M.P, M.L);
            JsToStrV(P^.V, M);
            JsConcat(R, R.P, R.L, M.P, M.L);
          End;
        End
        Else If O^.Cls = JO_DATE Then JsCallMethod(V, 0, 0, 0, R)
        Else If O^.Cls = JO_LOCATION Then JvStr(R, JsPageUrl)
        Else JvStr(R, '[object Object]');
      End;
    JV_FUN : JvStr(R, 'function () { [code] }');
    JV_NAT : JvStr(R, 'function () { [native code] }');
    JV_NODE :
      Begin
        N := Pointer(V.P);
        If N^.Kind = NODE_TEXT Then JvStr(R, '[object Text]')
        Else If (N^.Tag = TAG_A) And HasAttr(N, 'href') Then JvStr(R, ResolveUrl(BaseUrl, GetAttr(N, 'href')))
        Else JvStr(R, '[object HTML' + UpStr(Copy(N^.Name, 1, 1)) + Copy(N^.Name, 2, 30) + 'Element]');
      End;
  Else
    JvStr(R, '');
  End;
End;

{ texte Pascal (messages, console) }
Function JsToPStr(Var V : TJV) : String;
Var R : TJV;
Begin
  JsToStrV(V, R);
  JsToPStr := ArGet(R.P, R.L);
End;

{ forme lisible pour la console : chaines entre guillemets dans les
  tableaux et objets }
Function JsInspect(Var V : TJV; Depth : LongInt) : String;
Var O : PJObj; S : String; K : LongInt; E : TJV; P : PJProp; Nd : PNode;
Begin
  If (V.K = JV_STR) And (Depth > 0) Then
  Begin
    JsInspect := '"' + Copy(ArGet(V.P, V.L), 1, 120) + '"';
    Exit;
  End;
  If (V.K = JV_OBJ) And (Depth < 2) Then
  Begin
    O := Pointer(V.P);
    If O^.IsArr Then
    Begin
      S := '[';
      For K := 0 To O^.Len - 1 Do
      Begin
        If K > 0 Then S := S + ', ';
        JsArrGet(O, K, E);
        S := S + JsInspect(E, Depth + 1);
        If Length(S) > 200 Then
        Begin
          S := S + '...';
          Break;
        End;
      End;
      JsInspect := S + ']';
      Exit;
    End;
    If O^.Cls = JO_PLAIN Then
    Begin
      S := '{';
      P := O^.Props;
      While P <> Nil Do
      Begin
        If Length(S) > 1 Then S := S + ', ';
        S := S + ArGet(P^.P, P^.L) + ': ' + JsInspect(P^.V, Depth + 1);
        If Length(S) > 200 Then
        Begin
          S := S + '...';
          Break;
        End;
        P := P^.Next;
      End;
      JsInspect := S + '}';
      Exit;
    End;
  End;
  If V.K = JV_NODE Then
  Begin
    Nd := Pointer(V.P);
    JsInspect := '<' + Nd^.Name + '>';
    Exit;
  End;
  JsInspect := JsToPStr(V);
End;

Function JsTypeOf(Var V : TJV) : String;
Begin
  Case V.K Of
    JV_UNDEF : JsTypeOf := 'undefined';
    JV_NULL : JsTypeOf := 'object';
    JV_BOOL : JsTypeOf := 'boolean';
    JV_NUM : JsTypeOf := 'number';
    JV_STR : JsTypeOf := 'string';
    JV_FUN, JV_NAT : JsTypeOf := 'function';
  Else
    JsTypeOf := 'object';
  End;
End;

{ egalite stricte (===) et large (==) }
Function JsStrictEq(Var A, B : TJV) : Boolean;
Begin
  JsStrictEq := False;
  If A.K <> B.K Then Exit;
  Case A.K Of
    JV_UNDEF, JV_NULL : JsStrictEq := True;
    JV_BOOL, JV_NUM : JsStrictEq := A.N = B.N;
    JV_STR : JsStrictEq := JsSame(A.P, A.L, B.P, B.L);
    JV_NAT : JsStrictEq := JsSame(A.P, A.L, B.P, B.L);
  Else
    JsStrictEq := A.P = B.P;
  End;
End;

Function JsLooseEq(Var A, B : TJV) : Boolean;
Var SA, SB : TJV;
Begin
  If A.K = B.K Then JsLooseEq := JsStrictEq(A, B)
  Else If ((A.K = JV_UNDEF) Or (A.K = JV_NULL)) And ((B.K = JV_UNDEF) Or (B.K = JV_NULL)) Then JsLooseEq := True
  Else If (A.K = JV_UNDEF) Or (A.K = JV_NULL) Or (B.K = JV_UNDEF) Or (B.K = JV_NULL) Then JsLooseEq := False
  Else If (A.K In [JV_NUM, JV_BOOL, JV_STR]) And (B.K In [JV_NUM, JV_BOOL, JV_STR]) Then
    JsLooseEq := JsToNum(A) = JsToNum(B)
  Else
  Begin
    JsToStrV(A, SA); JsToStrV(B, SB);
    JsLooseEq := JsSame(SA.P, SA.L, SB.P, SB.L);
  End;
End;

{ comparaison de chaines (ordre des octets) : <0, 0, >0 }
Function JsStrCmp(A1, L1, A2, L2 : LongInt) : LongInt;
Var K, C1, C2 : LongInt;
Begin
  For K := 0 To MinI(L1, L2) - 1 Do
  Begin
    C1 := RdB(A1 + K); C2 := RdB(A2 + K);
    If C1 <> C2 Then
    Begin
      JsStrCmp := C1 - C2;
      Exit;
    End;
  End;
  JsStrCmp := L1 - L2;
End;

{ ---------------- portees ---------------- }

Function JsNewEnv(Parent : PJEnv) : PJEnv;
Var E : PJEnv;
Begin
  E := Pointer(ArAlloc(SizeOf(TJEnv)));
  If E = Nil Then JsAbort('Erreur : memoire de la page epuisee')
  Else E^.Parent := Parent;
  JsNewEnv := E;
End;

Function JsEnvFind(E : PJEnv; A, L : LongInt) : PJProp;
Var P : PJProp;
Begin
  JsEnvFind := Nil;
  While E <> Nil Do
  Begin
    P := E^.Vars;
    While P <> Nil Do
    Begin
      If JsSame(P^.P, P^.L, A, L) Then
      Begin
        JsEnvFind := P;
        Exit;
      End;
      P := P^.Next;
    End;
    E := E^.Parent;
  End;
End;

Procedure JsDeclare(E : PJEnv; A, L : LongInt; Var V : TJV; Flags : LongInt);
Var P : PJProp;
Begin
  If E = Nil Then Exit;
  P := E^.Vars;
  While P <> Nil Do
  Begin
    If JsSame(P^.P, P^.L, A, L) Then
    Begin
      P^.V := V; P^.Flags := Flags;
      Exit;
    End;
    P := P^.Next;
  End;
  P := Pointer(ArAlloc(SizeOf(TJProp)));
  If P = Nil Then
  Begin
    JsAbort('Erreur : memoire de la page epuisee');
    Exit;
  End;
  P^.P := A; P^.L := L; P^.V := V; P^.Flags := Flags;
  P^.Next := E^.Vars;
  E^.Vars := P;
End;

Var
  JsEnv : PJEnv;                 { portee courante }

{ declarations "function" d'un bloc : definies avant son execution }
Procedure JsHoist(First : PJN);
Var S : PJN; F : PJFun; V : TJV;
Begin
  S := First;
  While S <> Nil Do
  Begin
    If S^.T = JN_FUNDECL Then
    Begin
      F := Pointer(ArAlloc(SizeOf(TJFun)));
      If F = Nil Then Exit;
      F^.Params := S^.A; F^.Body := S^.B; F^.Env := JsEnv; F^.NP := S^.P; F^.NL := S^.L;
      V.K := JV_FUN; V.N := 0; V.P := LongInt(F); V.L := 0;
      JsDeclare(JsEnv, S^.P, S^.L, V, 0);
    End;
    S := S^.Next;
  End;
End;

{ ---------------- appels de fonctions ---------------- }

Procedure JsCallFun(F : PJFun; Var ThisV : TJV; Argc : LongInt; Var R : TJV);
Var SaveEnv : PJEnv; SaveThis, V, Rest : TJV; P : PJN; I : LongInt; O : PJObj;
Begin
  JvUndef(R);
  If JsDepth >= JS_MAXDEPTH Then
  Begin
    JsThrowMsg('RangeError: trop d''appels imbriques (recursion)');
    Exit;
  End;
  Inc(JsDepth);
  SaveEnv := JsEnv; SaveThis := JsThis;
  JsEnv := JsNewEnv(F^.Env);
  If JsEnv = Nil Then
  Begin
    JsEnv := SaveEnv;
    Dec(JsDepth);
    Exit;
  End;
  JsEnv^.IsFunc := True;
  If F^.Arrow Then JsThis := F^.ThisV Else JsThis := ThisV;
  { parametres (valeurs par defaut, reste) }
  P := F^.Params; I := 0;
  While P <> Nil Do
  Begin
    If P^.Op = 1 Then
    Begin
      O := JsNewArr;
      While I < Argc Do
      Begin
        JsArg(Argc, I, V);
        JsArrPush(O, V);
        Inc(I);
      End;
      JvObjV(Rest, O);
      JsDeclare(JsEnv, P^.P, P^.L, Rest, 0);
    End
    Else
    Begin
      JsArg(Argc, I, V);
      If (V.K = JV_UNDEF) And (P^.B <> Nil) Then JsEval(P^.B, V);
      JsDeclare(JsEnv, P^.P, P^.L, V, 0);
    End;
    Inc(I);
    P := P^.Next;
  End;
  { arguments }
  If Not F^.Arrow Then
  Begin
    O := JsNewArr;
    For I := 0 To Argc - 1 Do
    Begin
      JsArg(Argc, I, V);
      JsArrPush(O, V);
    End;
    JvObjV(V, O);
    JvStr(Rest, 'arguments');
    JsDeclare(JsEnv, Rest.P, Rest.L, V, 0);
  End;
  If F^.ExprBody Then
  Begin
    JsEval(F^.Body, R);
  End
  Else
  Begin
    JsHoist(F^.Body^.A);
    JsExec(F^.Body);
    If JsCtl = JC_RET Then
    Begin
      R := JsRet;
      JsCtl := JC_NONE;
    End
    Else If (JsCtl = JC_BREAK) Or (JsCtl = JC_CONT) Then JsCtl := JC_NONE;
  End;
  JsEnv := SaveEnv; JsThis := SaveThis;
  Dec(JsDepth);
End;

{ appel d'une valeur fonction ; les Argc arguments sont sur la pile }
Procedure JsCallValue(Var F, ThisV : TJV; Argc : LongInt; Var R : TJV);
Begin
  JvUndef(R);
  If F.K = JV_FUN Then JsCallFun(Pointer(F.P), ThisV, Argc, R)
  Else If F.K = JV_NAT Then JsCallNative(ArGet(F.P, F.L), ThisV, Argc, R)
  Else JsThrowMsg('TypeError: ce n''est pas une fonction');
End;

{ arguments d'un appel : evalues puis empiles ; rend leur nombre (-1 si erreur) }
Function JsPushArgs(A : PJN) : LongInt;
Var N, K : LongInt; V, E : TJV;
Begin
  N := 0;
  While A <> Nil Do
  Begin
    If A^.T = JN_SPREAD Then
    Begin
      JsEval(A^.A, V);
      If (JvArr(V) <> Nil) Then
      Begin
        For K := 0 To JvLen(V) - 1 Do
        Begin
          JsArrGet(Pointer(V.P), K, E);
          If JsPush(E) Then Inc(N);
        End;
        A := A^.Next;
        Continue;
      End;
    End
    Else JsEval(A, V);
    If JsCtl = JC_THROW Then
    Begin
      JsSp := JsSp - N;
      JsPushArgs := -1;
      Exit;
    End;
    If Not JsPush(V) Then
    Begin
      JsSp := JsSp - N;
      JsThrowMsg('RangeError: trop d''arguments');
      JsPushArgs := -1;
      Exit;
    End;
    Inc(N);
    A := A^.Next;
  End;
  JsPushArgs := N;
End;

{ nom de propriete d'un acces "o[k]" : chaine de l'arene }
Procedure JsKeyOf(Var K : TJV; Var R : TJV);
Begin
  If K.K = JV_STR Then R := K Else JsToStrV(K, R);
End;

{ indice entier d'une cle ("3", 3) ou -1 }
Function JsIndexOf(Var K : TJV) : LongInt;
Var D : Double;
Begin
  JsIndexOf := -1;
  If K.K = JV_NUM Then D := K.N
  Else If (K.K = JV_STR) And (K.L > 0) And (K.L < 10) And (Chr(RdB(K.P)) In ['0'..'9']) Then D := JsParseNum(K.P, K.L, True)
  Else Exit;
  If JsIsNaN(D) Or (D < 0) Or (D > 1000000000) Or (D <> JsFTrunc(D)) Then Exit;
  JsIndexOf := Trunc(D);
End;

{ lecture o[k] }
Procedure JsGetIndex(Var O, K : TJV; Var R : TJV);
Var I : LongInt; KS : TJV; Ob : PJObj;
Begin
  I := JsIndexOf(K);
  If (JvArr(O) <> Nil) And (I >= 0) Then
  Begin
    JsArrGet(Pointer(O.P), I, R);
    Exit;
  End;
  If (O.K = JV_STR) And (I >= 0) Then
  Begin
    If I < O.L Then JvStrAL(R, O.P + I, 1) Else JvUndef(R);
    Exit;
  End;
  JsKeyOf(K, KS);
  JsGetMember(O, KS.P, KS.L, R);
End;

Procedure JsSetIndex(Var O, K, V : TJV);
Var I : LongInt; KS : TJV;
Begin
  I := JsIndexOf(K);
  If (JvArr(O) <> Nil) And (I >= 0) Then
  Begin
    JsArrSet(Pointer(O.P), I, V);
    Exit;
  End;
  JsKeyOf(K, KS);
  JsSetMember(O, KS.P, KS.L, V);
End;

{ valeur d'un identifiant : portees, puis objets globaux du navigateur }
Procedure JsGetIdent(A, L : LongInt; Var R : TJV);
Var P : PJProp; W : TJV;
Begin
  P := JsEnvFind(JsEnv, A, L);
  If P <> Nil Then
  Begin
    R := P^.V;
    Exit;
  End;
  { proprietes de window (window.x = 1 puis x) }
  If JsWindow <> Nil Then
  Begin
    P := JsFindProp(JsWindow, A, L);
    If P <> Nil Then
    Begin
      R := P^.V;
      Exit;
    End;
    JvObjV(W, JsWindow);
    JsGetMember(W, A, L, R);
    If R.K <> JV_UNDEF Then Exit;
  End;
  If JsSameS(A, L, 'NaN') Then JvNum(R, JsNaN)
  Else If JsSameS(A, L, 'Infinity') Then JvNum(R, JsInf)
  Else JsThrowMsg('ReferenceError: ' + Copy(ArGet(A, L), 1, 60) + ' n''est pas d' + Chr(130) + 'fini');
End;

Procedure JsSetIdent(A, L : LongInt; Var V : TJV);
Var P : PJProp; W : TJV;
Begin
  P := JsEnvFind(JsEnv, A, L);
  If P <> Nil Then
  Begin
    If (P^.Flags And 1) <> 0 Then
    Begin
      JsThrowMsg('TypeError: affectation d''une constante : ' + Copy(ArGet(A, L), 1, 60));
      Exit;
    End;
    P^.V := V;
    Exit;
  End;
  { variable implicite : globale (propriete de window) }
  If JsSameS(A, L, 'location') Or JsSameS(A, L, 'onload') Or JsSameS(A, L, 'status') Then
  Begin
    JvObjV(W, JsWindow);
    JsSetMember(W, A, L, V);
    Exit;
  End;
  JsDeclare(JsGlobal, A, L, V, 0);
End;

{ ---------------- operateurs ---------------- }

Procedure JsBinary(Op : LongInt; Var A, B : TJV; Var R : TJV);
Var SA, SB : TJV; X, Y : Double; IA, IB : LongInt; O : PJObj;
Begin
  Case Op Of
    1 :
      Begin
        If (A.K = JV_STR) Or (B.K = JV_STR) Or ((A.K In [JV_OBJ, JV_NODE, JV_FUN]) And Not ((JvCls(A) = JO_DATE))) Or
           ((B.K In [JV_OBJ, JV_NODE, JV_FUN]) And Not ((JvCls(B) = JO_DATE))) Then
        Begin
          JsToStrV(A, SA); JsToStrV(B, SB);
          JsConcat(R, SA.P, SA.L, SB.P, SB.L);
        End
        Else JvNum(R, JsToNum(A) + JsToNum(B));
      End;
    2 : JvNum(R, JsToNum(A) - JsToNum(B));
    3 : JvNum(R, JsToNum(A) * JsToNum(B));
    4 :
      Begin
        X := JsToNum(A); Y := JsToNum(B);
        If Y = 0 Then
        Begin
          If (X = 0) Or JsIsNaN(X) Then JvNum(R, JsNaN)
          Else If X > 0 Then JvNum(R, JsInf) Else JvNum(R, -JsInf);
        End
        Else JvNum(R, X / Y);
      End;
    5 :
      Begin
        X := JsToNum(A); Y := JsToNum(B);
        If (Y = 0) Or JsIsNaN(X) Or JsIsNaN(Y) Then JvNum(R, JsNaN)
        Else JvNum(R, X - Y * JsFTrunc(X / Y));
      End;
    6, 7, 8, 9 :
      Begin
        If (A.K = JV_STR) And (B.K = JV_STR) Then
        Begin
          IA := JsStrCmp(A.P, A.L, B.P, B.L);
          Case Op Of
            6 : JvBool(R, IA < 0);
            7 : JvBool(R, IA > 0);
            8 : JvBool(R, IA <= 0);
            9 : JvBool(R, IA >= 0);
          End;
        End
        Else
        Begin
          X := JsToNum(A); Y := JsToNum(B);
          If JsIsNaN(X) Or JsIsNaN(Y) Then JvBool(R, False)
          Else
            Case Op Of
              6 : JvBool(R, X < Y);
              7 : JvBool(R, X > Y);
              8 : JvBool(R, X <= Y);
              9 : JvBool(R, X >= Y);
            End;
        End;
      End;
    10 : JvBool(R, JsLooseEq(A, B));
    11 : JvBool(R, Not JsLooseEq(A, B));
    12 : JvBool(R, JsStrictEq(A, B));
    13 : JvBool(R, Not JsStrictEq(A, B));
    14 : JvNum(R, JsToInt(A) And JsToInt(B));
    15 : JvNum(R, JsToInt(A) Or JsToInt(B));
    16 : JvNum(R, JsToInt(A) Xor JsToInt(B));
    17 : JvNum(R, JsToInt(A) Shl (JsToInt(B) And 31));
    18 :
      Begin
        IA := JsToInt(A); IB := JsToInt(B) And 31;
        If IA >= 0 Then JvNum(R, IA Shr IB)
        Else JvNum(R, -((-IA - 1) Shr IB) - 1);
      End;
    19 :
      Begin
        IA := JsToInt(A); IB := JsToInt(B) And 31;
        X := IA;
        If X < 0 Then X := X + 4294967296.0;
        While IB > 0 Do
        Begin
          X := JsFTrunc(X / 2); Dec(IB);
        End;
        JvNum(R, X);
      End;
    20 :
      Begin
        X := JsToNum(A); Y := JsToNum(B);
        If (Abs(Y) < 1000) And (Y = JsFTrunc(Y)) Then
        Begin
          R.N := 1;
          IA := Trunc(Abs(Y));
          While IA > 0 Do
          Begin
            R.N := R.N * X; Dec(IA);
          End;
          If Y < 0 Then R.N := 1 / R.N;
          JvNum(R, R.N);
        End
        Else If X > 0 Then JvNum(R, Exp(Y * Ln(X)))
        Else JvNum(R, JsNaN);
      End;
    21 :
      Begin
        { instanceof : Array, Date, Error, Object }
        JvBool(R, False);
        If (A.K = JV_OBJ) And (B.K = JV_NAT) Then
        Begin
          O := Pointer(A.P);
          SB.K := 0;
          If JsSameS(B.P, B.L, 'Array') Then JvBool(R, O^.IsArr)
          Else If JsSameS(B.P, B.L, 'Date') Then JvBool(R, O^.Cls = JO_DATE)
          Else If JsSameS(B.P, B.L, 'Error') Then JvBool(R, O^.Cls = JO_ERROR)
          Else If JsSameS(B.P, B.L, 'Object') Then JvBool(R, True);
        End;
      End;
    22 :
      Begin
        { "cle" in objet }
        JvBool(R, False);
        If B.K = JV_OBJ Then
        Begin
          O := Pointer(B.P);
          IA := JsIndexOf(A);
          If O^.IsArr And (IA >= 0) Then JvBool(R, IA < O^.Len)
          Else
          Begin
            JsKeyOf(A, SA);
            JvBool(R, JsFindProp(O, SA.P, SA.L) <> Nil);
          End;
        End;
      End;
  Else
    JvUndef(R);
  End;
End;

{ affectation a une cible (identifiant, membre, indice) }
Procedure JsAssign(T : PJN; Var V : TJV);
Var O, K : TJV;
Begin
  Case T^.T Of
    JN_IDENT : JsSetIdent(T^.P, T^.L, V);
    JN_MEMBER :
      Begin
        JsEval(T^.A, O);
        If JsCtl = JC_THROW Then Exit;
        JsSetMember(O, T^.P, T^.L, V);
      End;
    JN_INDEX :
      Begin
        JsEval(T^.A, O);
        If JsCtl = JC_THROW Then Exit;
        JsEval(T^.B, K);
        If JsCtl = JC_THROW Then Exit;
        JsSetIndex(O, K, V);
      End;
  End;
End;

Procedure JsMakeFun(N : PJN; Var R : TJV);
Var F : PJFun;
Begin
  F := Pointer(ArAlloc(SizeOf(TJFun)));
  If F = Nil Then
  Begin
    JsAbort('Erreur : memoire de la page epuisee');
    JvUndef(R);
    Exit;
  End;
  F^.Params := N^.A; F^.Env := JsEnv; F^.NP := N^.P; F^.NL := N^.L;
  F^.Arrow := N^.Op >= 1;
  F^.ExprBody := N^.Op = 2;
  If F^.ExprBody Then F^.Body := N^.C Else F^.Body := N^.B;
  F^.ThisV := JsThis;
  R.K := JV_FUN; R.N := 0; R.P := LongInt(F); R.L := 0;
End;

Procedure JsEval(N : PJN; Var R : TJV);
Var A, B, C, ThisV : TJV; Argc : LongInt; O : PJObj; E : PJN; D : Double;
Begin
  JvUndef(R);
  If (N = Nil) Or Not JsStep Then Exit;
  Case N^.T Of
    JN_NUM : JvNum(R, N^.N);
    JN_STR : JvStrAL(R, N^.P, N^.L);
    JN_TRUE : JvBool(R, True);
    JN_FALSE : JvBool(R, False);
    JN_NULL : R.K := JV_NULL;
    JN_UNDEF : ;
    JN_THIS : R := JsThis;
    JN_IDENT : JsGetIdent(N^.P, N^.L, R);
    JN_FUNC : JsMakeFun(N, R);
    JN_ARRAY :
      Begin
        O := JsNewArr;
        E := N^.A;
        While (E <> Nil) And (JsCtl <> JC_THROW) Do
        Begin
          If E^.T = JN_SPREAD Then
          Begin
            { ...tableau ou ...chaine }
            JsEval(E^.A, A);
            If (JvArr(A) <> Nil) Then
              For Argc := 0 To JvLen(A) - 1 Do
              Begin
                JsArrGet(Pointer(A.P), Argc, B);
                JsArrPush(O, B);
              End
            Else If A.K = JV_STR Then
              For Argc := 0 To A.L - 1 Do
              Begin
                JvStrAL(B, A.P + Argc, 1);
                JsArrPush(O, B);
              End;
          End
          Else
          Begin
            JsEval(E, A);
            JsArrPush(O, A);
          End;
          E := E^.Next;
        End;
        If O <> Nil Then JvObjV(R, O);
      End;
    JN_OBJECT :
      Begin
        O := JsNewObj;
        E := N^.A;
        While (E <> Nil) And (JsCtl <> JC_THROW) Do
        Begin
          JsEval(E^.A, A);
          JsSetPropAL(O, E^.P, E^.L, A);
          E := E^.Next;
        End;
        If O <> Nil Then JvObjV(R, O);
      End;
    JN_MEMBER :
      Begin
        JsEval(N^.A, A);
        If JsCtl = JC_THROW Then Exit;
        If (A.K = JV_UNDEF) Or (A.K = JV_NULL) Then
          JsThrowMsg('TypeError: impossible de lire "' + Copy(ArGet(N^.P, N^.L), 1, 40) + '" de ' + JsToPStr(A))
        Else JsGetMember(A, N^.P, N^.L, R);
      End;
    JN_INDEX :
      Begin
        JsEval(N^.A, A);
        If JsCtl = JC_THROW Then Exit;
        JsEval(N^.B, B);
        If JsCtl = JC_THROW Then Exit;
        If (A.K = JV_UNDEF) Or (A.K = JV_NULL) Then
          JsThrowMsg('TypeError: impossible de lire la propriete ' + JsToPStr(B) + ' de ' + JsToPStr(A))
        Else JsGetIndex(A, B, R);
      End;
    JN_CALL :
      Begin
        E := N^.A;
        If (E^.T = JN_MEMBER) Or (E^.T = JN_INDEX) Then
        Begin
          { methode : this = objet }
          JsEval(E^.A, ThisV);
          If JsCtl = JC_THROW Then Exit;
          If (ThisV.K = JV_UNDEF) Or (ThisV.K = JV_NULL) Then
          Begin
            JsThrowMsg('TypeError: ' + JsToPStr(ThisV) + ' n''a pas de methodes');
            Exit;
          End;
          If E^.T = JN_MEMBER Then
          Begin
            C.P := E^.P; C.L := E^.L;
          End
          Else
          Begin
            JsEval(E^.B, B);
            If JsCtl = JC_THROW Then Exit;
            JsKeyOf(B, C);
          End;
          { methode definie par le script (propriete fonction) ? }
          JvUndef(A);
          If ThisV.K = JV_OBJ Then
            If JsFindProp(Pointer(ThisV.P), C.P, C.L) <> Nil Then A := JsFindProp(Pointer(ThisV.P), C.P, C.L)^.V;
          Argc := JsPushArgs(N^.B);
          If Argc < 0 Then Exit;
          If (A.K = JV_FUN) Or (A.K = JV_NAT) Then JsCallValue(A, ThisV, Argc, R)
          Else JsCallMethod(ThisV, C.P, C.L, Argc, R);
          JsSp := JsSp - Argc;
        End
        Else
        Begin
          JsEval(E, A);
          If JsCtl = JC_THROW Then Exit;
          Argc := JsPushArgs(N^.B);
          If Argc < 0 Then Exit;
          JvUndef(ThisV);
          If (A.K <> JV_FUN) And (A.K <> JV_NAT) Then
          Begin
            If E^.T = JN_IDENT Then
              JsThrowMsg('TypeError: ' + Copy(ArGet(E^.P, E^.L), 1, 60) + ' n''est pas une fonction')
            Else JsThrowMsg('TypeError: ce n''est pas une fonction');
          End
          Else JsCallValue(A, ThisV, Argc, R);
          JsSp := JsSp - Argc;
        End;
      End;
    JN_NEW :
      Begin
        JsEval(N^.A, A);
        If JsCtl = JC_THROW Then Exit;
        Argc := JsPushArgs(N^.B);
        If Argc < 0 Then Exit;
        If A.K = JV_NAT Then
        Begin
          { constructeur natif : Date, Array, Object, Error... }
          JvStr(ThisV, 'new');
          JsCallNative(ArGet(A.P, A.L), ThisV, Argc, R);
        End
        Else If A.K = JV_FUN Then
        Begin
          O := JsNewObj;
          JvObjV(ThisV, O);
          JsCallValue(A, ThisV, Argc, R);
          If (R.K <> JV_OBJ) And (JsCtl <> JC_THROW) Then R := ThisV;
        End
        Else JsThrowMsg('TypeError: ce n''est pas un constructeur');
        JsSp := JsSp - Argc;
      End;
    JN_UNARY :
      Begin
        JsEval(N^.A, A);
        If JsCtl = JC_THROW Then Exit;
        Case N^.Op Of
          33 : JvBool(R, Not JsToBool(A));
          45 : JvNum(R, -JsToNum(A));
          43 : JvNum(R, JsToNum(A));
          126 : JvNum(R, Not JsToInt(A));
          118 : JvUndef(R);
        End;
      End;
    JN_TYPEOF :
      Begin
        If N^.A^.T = JN_IDENT Then
        Begin
          { typeof x : sans ReferenceError si x n'existe pas }
          JsGetIdent(N^.A^.P, N^.A^.L, A);
          If JsCtl = JC_THROW Then
          Begin
            JsCtl := JC_NONE;
            JvUndef(A);
          End;
        End
        Else
        Begin
          JsEval(N^.A, A);
          If JsCtl = JC_THROW Then Exit;
        End;
        JvStr(R, JsTypeOf(A));
      End;
    JN_DELETE :
      Begin
        JvBool(R, True);
        If N^.A^.T = JN_MEMBER Then
        Begin
          JsEval(N^.A^.A, A);
          JvUndef(B);
          If (A.K = JV_OBJ) And (JsCtl <> JC_THROW) Then JsSetPropAL(Pointer(A.P), N^.A^.P, N^.A^.L, B);
        End;
      End;
    JN_BINARY :
      Begin
        JsEval(N^.A, A);
        If JsCtl = JC_THROW Then Exit;
        JsEval(N^.B, B);
        If JsCtl = JC_THROW Then Exit;
        JsBinary(N^.Op, A, B, R);
      End;
    JN_LOGIC :
      Begin
        JsEval(N^.A, A);
        If JsCtl = JC_THROW Then Exit;
        Case N^.Op Of
          30 : If JsToBool(A) Then JsEval(N^.B, R) Else R := A;
          31 : If JsToBool(A) Then R := A Else JsEval(N^.B, R);
          32 : If (A.K = JV_UNDEF) Or (A.K = JV_NULL) Then JsEval(N^.B, R) Else R := A;
        End;
      End;
    JN_COND :
      Begin
        JsEval(N^.A, A);
        If JsCtl = JC_THROW Then Exit;
        If JsToBool(A) Then JsEval(N^.B, R) Else JsEval(N^.C, R);
      End;
    JN_ASSIGN :
      Begin
        If N^.Op = 0 Then JsEval(N^.B, R)
        Else
        Begin
          JsEval(N^.A, A);
          If JsCtl = JC_THROW Then Exit;
          JsEval(N^.B, B);
          If JsCtl = JC_THROW Then Exit;
          JsBinary(N^.Op, A, B, R);
        End;
        If JsCtl = JC_THROW Then Exit;
        JsAssign(N^.A, R);
      End;
    JN_PREINC, JN_POSTINC :
      Begin
        JsEval(N^.A, A);
        If JsCtl = JC_THROW Then Exit;
        D := JsToNum(A);
        JvNum(B, D + N^.Op);
        JsAssign(N^.A, B);
        If N^.T = JN_PREINC Then R := B Else JvNum(R, D);
      End;
    JN_SEQ :
      Begin
        JsEval(N^.A, A);
        If JsCtl = JC_THROW Then Exit;
        JsEval(N^.B, R);
      End;
  Else
    JsThrowMsg('Erreur interne : expression inconnue');
  End;
End;

{ suite d'instructions ; s'arrete sur break, continue, return, throw }
Procedure JsExecList(S : PJN);
Begin
  While (S <> Nil) And (JsCtl = JC_NONE) Do
  Begin
    JsExec(S);
    S := S^.Next;
  End;
End;

Procedure JsExecVar(N : PJN);
Var D : PJN; V : TJV; Fl : LongInt; Fe : PJEnv;
Begin
  D := N^.A;
  If N^.Op = 2 Then Fl := 1 Else Fl := 0;
  While (D <> Nil) And (JsCtl = JC_NONE) Do
  Begin
    JvUndef(V);
    If D^.A <> Nil Then JsEval(D^.A, V);
    If JsCtl <> JC_NONE Then Exit;
    If N^.Op = 0 Then
    Begin
      { var : portee de la fonction englobante }
      Fe := JsEnv;
      While (Fe <> Nil) And Not Fe^.IsFunc And (Fe^.Parent <> Nil) Do Fe := Fe^.Parent;
      If (D^.A <> Nil) Or (JsEnvFind(JsEnv, D^.P, D^.L) = Nil) Then JsDeclare(Fe, D^.P, D^.L, V, 0);
    End
    Else JsDeclare(JsEnv, D^.P, D^.L, V, Fl);
    D := D^.Next;
  End;
End;

Procedure JsExec(N : PJN);
Var V, K, Obj : TJV; SaveEnv : PJEnv; C : PJN; Hit : Boolean; I : LongInt; O : PJObj; P : PJProp;
    ExcSave : TJV; CtlSave : LongInt; RetSave : TJV;
Begin
  If (N = Nil) Or Not JsStep Then Exit;
  Case N^.T Of
    JN_EMPTY, JN_FUNDECL : ;
    JN_EXPR : JsEval(N^.A, V);
    JN_VAR : JsExecVar(N);
    JN_BLOCK :
      If N^.Op = 0 Then JsExecList(N^.A)
      Else
      Begin
        SaveEnv := JsEnv;
        JsEnv := JsNewEnv(JsEnv);
        If JsEnv = Nil Then
        Begin
          JsEnv := SaveEnv;
          Exit;
        End;
        JsHoist(N^.A);
        JsExecList(N^.A);
        JsEnv := SaveEnv;
      End;
    JN_IF :
      Begin
        JsEval(N^.A, V);
        If JsCtl <> JC_NONE Then Exit;
        If JsToBool(V) Then JsExec(N^.B) Else JsExec(N^.C);
      End;
    JN_WHILE, JN_DOWHILE :
      Begin
        Hit := N^.T = JN_DOWHILE;
        While JsCtl = JC_NONE Do
        Begin
          If Not Hit Then
          Begin
            JsEval(N^.A, V);
            If (JsCtl <> JC_NONE) Or Not JsToBool(V) Then Break;
          End;
          Hit := False;
          JsExec(N^.B);
          If JsCtl = JC_BREAK Then
          Begin
            JsCtl := JC_NONE;
            Break;
          End;
          If JsCtl = JC_CONT Then JsCtl := JC_NONE;
          If (N^.T = JN_DOWHILE) And (JsCtl = JC_NONE) Then
          Begin
            JsEval(N^.A, V);
            If (JsCtl <> JC_NONE) Or Not JsToBool(V) Then Break;
            Hit := True;
          End;
        End;
      End;
    JN_FOR :
      Begin
        SaveEnv := JsEnv;
        JsEnv := JsNewEnv(JsEnv);
        If JsEnv = Nil Then
        Begin
          JsEnv := SaveEnv;
          Exit;
        End;
        If N^.A <> Nil Then
        Begin
          If N^.A^.T = JN_VAR Then JsExecVar(N^.A) Else JsEval(N^.A, V);
        End;
        While JsCtl = JC_NONE Do
        Begin
          If N^.B <> Nil Then
          Begin
            JsEval(N^.B, V);
            If (JsCtl <> JC_NONE) Or Not JsToBool(V) Then Break;
          End;
          JsExec(N^.D);
          If JsCtl = JC_BREAK Then
          Begin
            JsCtl := JC_NONE;
            Break;
          End;
          If JsCtl = JC_CONT Then JsCtl := JC_NONE;
          If (JsCtl = JC_NONE) And (N^.C <> Nil) Then JsEval(N^.C, V);
        End;
        JsEnv := SaveEnv;
      End;
    JN_FORIN :
      Begin
        JsEval(N^.B, Obj);
        If JsCtl <> JC_NONE Then Exit;
        SaveEnv := JsEnv;
        JsEnv := JsNewEnv(JsEnv);
        If JsEnv = Nil Then
        Begin
          JsEnv := SaveEnv;
          Exit;
        End;
        { cible : var x / let x / x }
        If N^.A^.T = JN_VAR Then C := N^.A^.A Else C := N^.A;
        If (Obj.K = JV_OBJ) Then
        Begin
          O := Pointer(Obj.P);
          If O^.IsArr Then
          Begin
            I := 0;
            While (I < O^.Len) And (JsCtl = JC_NONE) Do
            Begin
              If N^.Op = 1 Then JsArrGet(O, I, V) Else JvStr(V, IStr(I));
              If C^.T = JN_DECL Then JsDeclare(JsEnv, C^.P, C^.L, V, 0) Else JsAssign(C, V);
              JsExec(N^.C);
              If JsCtl = JC_BREAK Then
              Begin
                JsCtl := JC_NONE;
                Break;
              End;
              If JsCtl = JC_CONT Then JsCtl := JC_NONE;
              Inc(I);
            End;
          End
          Else
          Begin
            P := O^.Props;
            While (P <> Nil) And (JsCtl = JC_NONE) Do
            Begin
              If N^.Op = 1 Then V := P^.V Else JvStrAL(V, P^.P, P^.L);
              If C^.T = JN_DECL Then JsDeclare(JsEnv, C^.P, C^.L, V, 0) Else JsAssign(C, V);
              JsExec(N^.C);
              If JsCtl = JC_BREAK Then
              Begin
                JsCtl := JC_NONE;
                Break;
              End;
              If JsCtl = JC_CONT Then JsCtl := JC_NONE;
              P := P^.Next;
            End;
          End;
        End
        Else If (Obj.K = JV_STR) And (N^.Op = 1) Then
        Begin
          I := 0;
          While (I < Obj.L) And (JsCtl = JC_NONE) Do
          Begin
            JvStrAL(V, Obj.P + I, 1);
            If C^.T = JN_DECL Then JsDeclare(JsEnv, C^.P, C^.L, V, 0) Else JsAssign(C, V);
            JsExec(N^.C);
            If JsCtl = JC_BREAK Then
            Begin
              JsCtl := JC_NONE;
              Break;
            End;
            If JsCtl = JC_CONT Then JsCtl := JC_NONE;
            Inc(I);
          End;
        End;
        JsEnv := SaveEnv;
      End;
    JN_RETURN :
      Begin
        JvUndef(JsRet);
        If N^.A <> Nil Then JsEval(N^.A, V) Else JvUndef(V);
        If JsCtl <> JC_NONE Then Exit;
        JsRet := V;
        JsCtl := JC_RET;
      End;
    JN_BREAK : JsCtl := JC_BREAK;
    JN_CONTINUE : JsCtl := JC_CONT;
    JN_THROW :
      Begin
        JsEval(N^.A, V);
        If JsCtl <> JC_NONE Then Exit;
        JsExc := V;
        JsCtl := JC_THROW;
      End;
    JN_TRY :
      Begin
        JsExec(N^.A);
        If (JsCtl = JC_THROW) And Not JsKill And (N^.B <> Nil) Then
        Begin
          JsCtl := JC_NONE;
          SaveEnv := JsEnv;
          JsEnv := JsNewEnv(JsEnv);
          If JsEnv <> Nil Then
          Begin
            If N^.L > 0 Then JsDeclare(JsEnv, N^.P, N^.L, JsExc, 2);
            JsExec(N^.B);
          End;
          JsEnv := SaveEnv;
        End;
        If (N^.C <> Nil) And Not JsKill Then
        Begin
          { finally : toujours execute, puis l'etat precedent reprend }
          CtlSave := JsCtl; ExcSave := JsExc; RetSave := JsRet;
          JsCtl := JC_NONE;
          JsExec(N^.C);
          If JsCtl = JC_NONE Then
          Begin
            JsCtl := CtlSave; JsExc := ExcSave; JsRet := RetSave;
          End;
        End;
      End;
    JN_SWITCH :
      Begin
        JsEval(N^.A, V);
        If JsCtl <> JC_NONE Then Exit;
        Hit := False;
        C := N^.B;
        While (C <> Nil) And Not Hit And (JsCtl = JC_NONE) Do
        Begin
          If C^.Op = 0 Then
          Begin
            JsEval(C^.A, K);
            If JsStrictEq(V, K) Then Hit := True Else C := C^.Next;
          End
          Else C := C^.Next;
        End;
        If Not Hit Then
        Begin
          C := N^.B;
          While (C <> Nil) And (C^.Op = 0) Do C := C^.Next;
        End;
        { execution a partir du cas trouve (passage aux suivants) }
        While (C <> Nil) And (JsCtl = JC_NONE) Do
        Begin
          JsExecList(C^.B);
          C := C^.Next;
        End;
        If JsCtl = JC_BREAK Then JsCtl := JC_NONE;
      End;
  Else
    JsEval(N, V);
  End;
End;

{ ---------------- objets natifs et DOM ---------------- }


Var
  JsDocObj, JsConObj, JsMathObj, JsJsonObj, JsNavObj, JsLocObj, JsScrObj, JsHistObj, JsStoreObj : PJObj;
  { auditeurs d'evenements (addEventListener) }
  JsLsN : LongInt;
  JsLsNode : Array[0..255] Of PNode;
  JsLsEv : Array[0..255] Of String[15];
  JsLsFn : Array[0..255] Of TJV;
  JsRand : LongInt;

Procedure JsArgStr(Argc, I : LongInt; Var R : TJV);
Var V : TJV;
Begin
  JsArg(Argc, I, V);
  JsToStrV(V, R);
End;

Function JsArgP(Argc, I : LongInt) : String;
Var V : TJV;
Begin
  JsArg(Argc, I, V);
  If V.K = JV_UNDEF Then JsArgP := '' Else JsArgP := JsToPStr(V);
End;

Function JsArgNum(Argc, I : LongInt; Def : Double) : Double;
Var V : TJV;
Begin
  JsArg(Argc, I, V);
  If V.K = JV_UNDEF Then JsArgNum := Def Else JsArgNum := JsToNum(V);
End;

Function JsArgInt(Argc, I, Def : LongInt) : LongInt;
Var V : TJV;
Begin
  JsArg(Argc, I, V);
  If V.K = JV_UNDEF Then JsArgInt := Def Else JsArgInt := JsToInt(V);
End;

{ recherche de B (longueur LB) dans A a partir de From ; -1 si absent }
Function JsFind(A, LA, B, LB, From : LongInt) : LongInt;
Var I, K : LongInt; Ok : Boolean;
Begin
  JsFind := -1;
  If From < 0 Then From := 0;
  For I := From To LA - LB Do
  Begin
    Ok := True;
    For K := 0 To LB - 1 Do
      If RdB(A + I + K) <> RdB(B + K) Then
      Begin
        Ok := False;
        Break;
      End;
    If Ok Then
    Begin
      JsFind := I;
      Exit;
    End;
  End;
End;

Procedure JsSub(Var S : TJV; I, J : LongInt; Var R : TJV);
Begin
  If I < 0 Then I := 0;
  If J > S.L Then J := S.L;
  If J <= I Then JvStrAL(R, 0, 0) Else JvStrAL(R, S.P + I, J - I);
End;

{ copie d'une chaine en changeant la casse }
Procedure JsCase(Var S : TJV; Up : Boolean; Var R : TJV);
Var A, K, C : LongInt;
Begin
  If S.L = 0 Then
  Begin
    R := S;
    Exit;
  End;
  A := ArAlloc(S.L);
  If A = 0 Then
  Begin
    JsAbort('Erreur : memoire de la page epuisee');
    Exit;
  End;
  For K := 0 To S.L - 1 Do
  Begin
    C := RdB(S.P + K);
    If Up And (Chr(C) In ['a'..'z']) Then C := C - 32
    Else If (Not Up) And (Chr(C) In ['A'..'Z']) Then C := C + 32
    Else If C >= 128 Then
    Begin
      { lettres accentuees de la page 437 }
      If Up Then
        Case C Of
          130 : C := 144; 135 : C := 128; 129 : C := 154; 132 : C := 142; 134 : C := 143; 148 : C := 153; 164 : C := 165;
        End
      Else
        Case C Of
          144 : C := 130; 128 : C := 135; 154 : C := 129; 142 : C := 132; 143 : C := 134; 153 : C := 148; 165 : C := 164;
        End;
    End;
    WrB(A + K, C);
  End;
  JvStrAL(R, A, S.L);
End;

Procedure JsSetResultArr(Var R : TJV; O : PJObj);
Begin
  If O = Nil Then JvUndef(R) Else JvObjV(R, O);
End;

{ ---------------- DOM : attributs, texte, serialisation ---------------- }

Procedure JsSetAttr(N : PNode; Nm : String; A, L : LongInt);
Var P : PAttr; D : LongInt;
Begin
  If (N = Nil) Or (N^.Kind <> NODE_ELEM) Then Exit;
  Nm := LowStr(Nm);
  D := 0;
  If L > 0 Then
  Begin
    D := ArAlloc(L);
    If D = 0 Then Exit;
    MemCopy(A, D, L);
  End;
  P := FindAttr(N, Nm);
  If P = Nil Then
  Begin
    P := Pointer(ArAlloc(SizeOf(TAttr)));
    If P = Nil Then Exit;
    P^.Name := Copy(Nm, 1, 31);
    P^.Next := N^.Attr;
    N^.Attr := P;
  End;
  P^.Val := D; P^.VLen := L;
  N^.Css := 0;
  JsDirty := True;
End;

Procedure JsSetAttrS(N : PNode; Nm, V : String);
Var T : TJV;
Begin
  JvStr(T, V);
  JsSetAttr(N, Nm, T.P, T.L);
End;

Procedure JsRemoveAttr(N : PNode; Nm : String);
Var P, Q : PAttr;
Begin
  If N = Nil Then Exit;
  Nm := LowStr(Nm);
  P := N^.Attr; Q := Nil;
  While P <> Nil Do
  Begin
    If P^.Name = Nm Then
    Begin
      If Q = Nil Then N^.Attr := P^.Next Else Q^.Next := P^.Next;
      N^.Css := 0;
      JsDirty := True;
      Exit;
    End;
    Q := P;
    P := P^.Next;
  End;
End;

{ valeur d'attribut (sans limite de longueur) }
Procedure JsGetAttrV(N : PNode; Nm : String; Var R : TJV);
Var P : PAttr;
Begin
  P := FindAttr(N, LowStr(Nm));
  If P = Nil Then R.K := JV_NULL Else JvStrAL(R, P^.Val, P^.VLen);
End;

{ texte d'un sous-arbre (textContent) }
Procedure JsTextOf(N : PNode; Var R : TJV);
Var C : PNode; T : TJV;
Begin
  If N = Nil Then
  Begin
    JvStrAL(R, 0, 0);
    Exit;
  End;
  If N^.Kind = NODE_TEXT Then
  Begin
    JvStrAL(R, N^.Txt, N^.TLen);
    Exit;
  End;
  JvStrAL(R, 0, 0);
  C := N^.First;
  While C <> Nil Do
  Begin
    If (C^.Kind = NODE_TEXT) Or ((C^.Kind = NODE_ELEM) And (C^.Tag <> TAG_SCRIPT) And (C^.Tag <> TAG_STYLE)) Then
    Begin
      JsTextOf(C, T);
      If T.L > 0 Then JsConcat(R, R.P, R.L, T.P, T.L);
    End;
    C := C^.Next;
    If JsKill Then Exit;
  End;
End;

Function JsNodeText(N : PNode) : String;
Var R : TJV;
Begin
  JsTextOf(N, R);
  JsNodeText := ArGet(R.P, R.L);
End;

Procedure JsAppendS(Var R : TJV; S : String);
Var T : TJV;
Begin
  JvStr(T, S);
  JsConcat(R, R.P, R.L, T.P, T.L);
End;

{ texte echappe pour le HTML }
Procedure JsAppendEsc(Var R : TJV; A, L : LongInt; Attr : Boolean);
Var K, S, C : LongInt;
Begin
  S := 0;
  For K := 0 To L - 1 Do
  Begin
    C := RdB(A + K);
    If (C = 60) Or (C = 62) Or (C = 38) Or (Attr And (C = 34)) Then
    Begin
      If K > S Then JsConcat(R, R.P, R.L, A + S, K - S);
      Case C Of
        60 : JsAppendS(R, '&lt;');
        62 : JsAppendS(R, '&gt;');
        38 : JsAppendS(R, '&amp;');
        34 : JsAppendS(R, '&quot;');
      End;
      S := K + 1;
    End;
  End;
  If L > S Then JsConcat(R, R.P, R.L, A + S, L - S);
End;

{ HTML d'un noeud (Self : balises comprises) }
Procedure JsSerialize(N : PNode; Self : Boolean; Var R : TJV);
Var C : PNode; P : PAttr;
Begin
  If (N = Nil) Or JsKill Then Exit;
  If N^.Kind = NODE_TEXT Then
  Begin
    JsAppendEsc(R, N^.Txt, N^.TLen, False);
    Exit;
  End;
  If N^.Kind <> NODE_ELEM Then Exit;
  If Self Then
  Begin
    JsAppendS(R, '<' + N^.Name);
    P := N^.Attr;
    While P <> Nil Do
    Begin
      JsAppendS(R, ' ' + P^.Name + '="');
      JsAppendEsc(R, P^.Val, P^.VLen, True);
      JsAppendS(R, '"');
      P := P^.Next;
    End;
    JsAppendS(R, '>');
    If IsVoid(N^.Name) Then Exit;
  End;
  C := N^.First;
  While C <> Nil Do
  Begin
    JsSerialize(C, True, R);
    C := C^.Next;
  End;
  If Self Then JsAppendS(R, '</' + N^.Name + '>');
End;

{ analyse d'un fragment HTML (A, L) : ses noeuds deviennent les enfants
  de Parent (avant Before, ou a la fin si Before = Nil) }
Procedure JsParseInto(Parent, Before : PNode; A, L : LongInt);
Var SB, SL : LongInt; SRoot, F, C, Nx, Prev : PNode; ST, SR, SBase : String; D : LongInt;
Begin
  If (Parent = Nil) Or (L <= 0) Then Exit;
  { copie : les noeuds texte bruts referencent le tampon analyse }
  D := ArAlloc(L);
  If D = 0 Then Exit;
  MemCopy(A, D, L);
  SB := SrcBuf; SL := SrcLen; SRoot := Root; ST := DocTitle; SR := RefreshUrl; SBase := BaseUrl;
  SrcBuf := D; SrcLen := L;
  ParseDocument;
  F := Root;
  SrcBuf := SB; SrcLen := SL; Root := SRoot; DocTitle := ST; RefreshUrl := SR; BaseUrl := SBase;
  If F = Nil Then Exit;
  { deplacer les enfants du document du fragment }
  C := F^.First;
  { on saute un <html>/<body> implicite s'il n'y en a pas : le parseur ne les cree pas }
  Prev := Nil;
  If Before <> Nil Then
  Begin
    Prev := Parent^.First;
    If Prev = Before Then Prev := Nil
    Else
      While (Prev <> Nil) And (Prev^.Next <> Before) Do Prev := Prev^.Next;
  End
  Else Prev := Parent^.Last;
  While C <> Nil Do
  Begin
    Nx := C^.Next;
    C^.Parent := Parent;
    C^.Next := Before;
    If Prev = Nil Then Parent^.First := C Else Prev^.Next := C;
    If Before = Nil Then Parent^.Last := C;
    Prev := C;
    C := Nx;
  End;
  JsDirty := True;
  JsRescan := True;
End;

Procedure JsClearChildren(N : PNode);
Begin
  N^.First := Nil; N^.Last := Nil;
  JsDirty := True;
End;

Procedure JsDetach(C : PNode);
Var P, Q : PNode;
Begin
  If (C = Nil) Or (C^.Parent = Nil) Then Exit;
  P := C^.Parent;
  If P^.First = C Then
  Begin
    P^.First := C^.Next;
    If P^.Last = C Then P^.Last := Nil;
  End
  Else
  Begin
    Q := P^.First;
    While (Q <> Nil) And (Q^.Next <> C) Do Q := Q^.Next;
    If Q <> Nil Then
    Begin
      Q^.Next := C^.Next;
      If P^.Last = C Then P^.Last := Q;
    End;
  End;
  C^.Parent := Nil; C^.Next := Nil;
  JsDirty := True;
End;

{ ---------------- DOM : recherches ---------------- }

Function JsById(N : PNode; Var Id : TJV) : PNode;
Var C, R : PNode; P : PAttr;
Begin
  JsById := Nil;
  If N = Nil Then Exit;
  If N^.Kind = NODE_ELEM Then
  Begin
    P := FindAttr(N, 'id');
    If (P <> Nil) And JsSame(P^.Val, P^.VLen, Id.P, Id.L) Then
    Begin
      JsById := N;
      Exit;
    End;
  End;
  C := N^.First;
  While C <> Nil Do
  Begin
    R := JsById(C, Id);
    If R <> Nil Then
    Begin
      JsById := R;
      Exit;
    End;
    C := C^.Next;
  End;
End;

{ selecteur simple : "#id", ".classe", "balise", "balise.classe", "[name=x]" ;
  une liste "a, b" ou une descendance "a b" garde la derniere partie }
Function JsMatchSel(N : PNode; Sel : String) : Boolean;
Var Tg, Cl, Id, Nm : String; K : LongInt; A : TJV;
Begin
  JsMatchSel := False;
  If (N = Nil) Or (N^.Kind <> NODE_ELEM) Then Exit;
  Tg := ''; Cl := ''; Id := ''; Nm := '';
  If Pos('[', Sel) > 0 Then
  Begin
    Nm := Copy(Sel, Pos('[', Sel) + 1, 255);
    Sel := Copy(Sel, 1, Pos('[', Sel) - 1);
    If Pos(']', Nm) > 0 Then Nm := Copy(Nm, 1, Pos(']', Nm) - 1);
  End;
  K := Pos('#', Sel);
  If K > 0 Then
  Begin
    Id := Copy(Sel, K + 1, 255);
    Sel := Copy(Sel, 1, K - 1);
    If Pos('.', Id) > 0 Then
    Begin
      Cl := Copy(Id, Pos('.', Id) + 1, 255);
      Id := Copy(Id, 1, Pos('.', Id) - 1);
    End;
  End;
  K := Pos('.', Sel);
  If K > 0 Then
  Begin
    Cl := Copy(Sel, K + 1, 255);
    Sel := Copy(Sel, 1, K - 1);
  End;
  Tg := LowStr(Sel);
  If (Tg <> '') And (Tg <> '*') And (Tg <> N^.Name) Then Exit;
  If (Id <> '') And (GetAttr(N, 'id') <> Id) Then Exit;
  If Cl <> '' Then
  Begin
    If Pos('.', Cl) > 0 Then Cl := Copy(Cl, 1, Pos('.', Cl) - 1);
    If Not HasClass(N, Cl) Then Exit;
  End;
  If Nm <> '' Then
  Begin
    K := Pos('=', Nm);
    If K = 0 Then
    Begin
      If Not HasAttr(N, LowStr(Nm)) Then Exit;
    End
    Else
    Begin
      Id := Copy(Nm, K + 1, 255);
      While (Length(Id) > 0) And (Id[1] In ['"', '''']) Do Delete(Id, 1, 1);
      While (Length(Id) > 0) And (Id[Length(Id)] In ['"', '''']) Do Delete(Id, Length(Id), 1);
      JsGetAttrV(N, LowStr(Copy(Nm, 1, K - 1)), A);
      If (A.K <> JV_STR) Or Not JsSameS(A.P, A.L, Id) Then Exit;
    End;
  End;
  JsMatchSel := True;
End;

{ Mode : 0 balise, 1 classe, 2 selecteur ; Sel : critere ; First : un seul }
Procedure JsCollect(N : PNode; Mode : LongInt; Sel : String; O : PJObj; First : Boolean);
Var C : PNode; Ok : Boolean; V : TJV;
Begin
  C := N^.First;
  While (C <> Nil) And Not JsKill Do
  Begin
    If C^.Kind = NODE_ELEM Then
    Begin
      Case Mode Of
        0 : Ok := (Sel = '*') Or (C^.Name = Sel);
        1 : Ok := HasClass(C, Sel);
      Else
        Ok := JsMatchSel(C, Sel);
      End;
      If Ok Then
      Begin
        JvNode(V, C);
        JsArrPush(O, V);
        If First Then Exit;
      End;
      JsCollect(C, Mode, Sel, O, First);
      If First And (O^.Len > 0) Then Exit;
    End;
    C := C^.Next;
  End;
End;

Function JsSelLast(S : String) : String;
Var K : LongInt;
Begin
  S := TrimS(S);
  K := Pos(',', S);
  If K > 0 Then S := TrimS(Copy(S, 1, K - 1));
  While Pos('>', S) > 0 Do S[Pos('>', S)] := ' ';
  S := TrimS(S);
  While Pos(' ', S) > 0 Do Delete(S, 1, Pos(' ', S));
  JsSelLast := S;
End;

Procedure JsQuery(N : PNode; Sel : String; All : Boolean; Var R : TJV);
Var O : PJObj;
Begin
  O := JsNewArr;
  If (O <> Nil) And (N <> Nil) Then JsCollect(N, 2, JsSelLast(Sel), O, Not All);
  If All Then JsSetResultArr(R, O)
  Else If (O <> Nil) And (O^.Len > 0) Then JsArrGet(O, 0, R)
  Else R.K := JV_NULL;
End;

{ ---------------- DOM : styles en ligne ---------------- }

{ backgroundColor -> background-color }
Function JsCssName(S : String) : String;
Var R : String; K : LongInt;
Begin
  R := '';
  For K := 1 To Length(S) Do
    If S[K] In ['A'..'Z'] Then R := R + '-' + Chr(Ord(S[K]) + 32) Else R := R + S[K];
  If R = 'css-float' Then R := 'float';
  JsCssName := R;
End;

{ valeur d'une propriete dans l'attribut style }
Function JsStyleGet(N : PNode; Prop : String) : String;
Var S, D, P, V : String; K : LongInt;
Begin
  JsStyleGet := '';
  S := GetAttr(N, 'style');
  While S <> '' Do
  Begin
    K := Pos(';', S);
    If K = 0 Then K := Length(S) + 1;
    D := Copy(S, 1, K - 1);
    Delete(S, 1, K);
    If Pos(':', D) > 0 Then
    Begin
      P := LowStr(TrimS(Copy(D, 1, Pos(':', D) - 1)));
      V := TrimS(Copy(D, Pos(':', D) + 1, 255));
      If P = Prop Then JsStyleGet := V;
    End;
  End;
End;

Procedure JsStyleSet(N : PNode; Prop, Val : String);
Var S, D, P, R : String; K : LongInt;
Begin
  S := GetAttr(N, 'style');
  R := '';
  While S <> '' Do
  Begin
    K := Pos(';', S);
    If K = 0 Then K := Length(S) + 1;
    D := TrimS(Copy(S, 1, K - 1));
    Delete(S, 1, K);
    If Pos(':', D) > 0 Then
    Begin
      P := LowStr(TrimS(Copy(D, 1, Pos(':', D) - 1)));
      If (P <> Prop) And (Length(R) + Length(D) < 230) Then R := R + D + '; ';
    End;
  End;
  If Val <> '' Then R := R + Prop + ': ' + Val;
  JsSetAttrS(N, 'style', R);
End;

{ ---------------- DOM : evenements ---------------- }

Procedure JsAddListener(N : PNode; Ev : String; Var F : TJV);
Var K : LongInt;
Begin
  For K := 0 To JsLsN - 1 Do
    If (JsLsNode[K] = N) And (JsLsEv[K] = Ev) And JsStrictEq(JsLsFn[K], F) Then Exit;
  If JsLsN > 255 Then Exit;
  JsLsNode[JsLsN] := N; JsLsEv[JsLsN] := Copy(Ev, 1, 15); JsLsFn[JsLsN] := F;
  Inc(JsLsN);
End;

Procedure JsRemoveListener(N : PNode; Ev : String; Var F : TJV);
Var K, J : LongInt;
Begin
  For K := 0 To JsLsN - 1 Do
    If (JsLsNode[K] = N) And (JsLsEv[K] = Ev) And JsStrictEq(JsLsFn[K], F) Then
    Begin
      For J := K To JsLsN - 2 Do
      Begin
        JsLsNode[J] := JsLsNode[J + 1]; JsLsEv[J] := JsLsEv[J + 1]; JsLsFn[J] := JsLsFn[J + 1];
      End;
      Dec(JsLsN);
      Exit;
    End;
End;

{ ---------------- Date ---------------- }

Function JsDaysFrom1970(Y, M, D : LongInt) : LongInt;
Var Days, K : LongInt;
Const Mdays : Array[1..12] Of LongInt = (31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31);
Begin
  Days := 0;
  For K := 1970 To Y - 1 Do
    If ((K Mod 4 = 0) And (K Mod 100 <> 0)) Or (K Mod 400 = 0) Then Days := Days + 366 Else Days := Days + 365;
  For K := 1 To M - 1 Do
  Begin
    Days := Days + Mdays[K];
    If (K = 2) And (((Y Mod 4 = 0) And (Y Mod 100 <> 0)) Or (Y Mod 400 = 0)) Then Inc(Days);
  End;
  JsDaysFrom1970 := Days + D - 1;
End;

{ millisecondes depuis 1970 (heure locale du systeme) }
Function JsNow : Double;
Var B : Array[0..7] Of Word; Y : LongInt;
Begin
  { SYSTEMTIME : annee, mois, jour de semaine, jour, heure, minute,
    seconde, millisecondes }
  GetLocalTime(LongInt(@B));
  Y := B[0];
  If Y < 1970 Then Y := 1970;
  JsNow := (JsDaysFrom1970(Y, MaxI(1, B[1]), MaxI(1, B[3])) * 86400.0 + B[4] * 3600.0 + B[5] * 60.0 + B[6]) * 1000.0 +
           B[7];
End;

{ ms -> champs : annee, mois (0..11), jour, heures, minutes, secondes, jour de semaine }
Procedure JsDateFields(T : Double; Var Y, Mo, D, H, Mi, S, Wd : LongInt);
Var Days, Dim : LongInt; Rest : Double;
Const Mdays : Array[1..12] Of LongInt = (31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31);
Begin
  Days := Trunc(JsFTrunc(T / 86400000.0));
  Rest := T - Days * 86400000.0;
  If Rest < 0 Then
  Begin
    Dec(Days);
    Rest := Rest + 86400000.0;
  End;
  Wd := (Days + 4) Mod 7;
  If Wd < 0 Then Wd := Wd + 7;
  Y := 1970;
  While True Do
  Begin
    If ((Y Mod 4 = 0) And (Y Mod 100 <> 0)) Or (Y Mod 400 = 0) Then Dim := 366 Else Dim := 365;
    If Days < Dim Then Break;
    Days := Days - Dim;
    Inc(Y);
  End;
  Mo := 1;
  While Mo < 12 Do
  Begin
    Dim := Mdays[Mo];
    If (Mo = 2) And (((Y Mod 4 = 0) And (Y Mod 100 <> 0)) Or (Y Mod 400 = 0)) Then Inc(Dim);
    If Days < Dim Then Break;
    Days := Days - Dim;
    Inc(Mo);
  End;
  Dec(Mo);
  D := Days + 1;
  S := Trunc(Rest / 1000);
  H := S Div 3600; Mi := (S Div 60) Mod 60; S := S Mod 60;
End;

Function Z2s(V : LongInt) : String;
Begin
  If V < 10 Then Z2s := '0' + IStr(V) Else Z2s := IStr(V);
End;

{ ---------------- JSON ---------------- }

Procedure JsJsonOf(Var V : TJV; Var R : TJV; Depth : LongInt);
Var O : PJObj; K : LongInt; E : TJV; P : PJProp; First : Boolean;
Begin
  If Depth > 20 Then
  Begin
    JsAppendS(R, 'null');
    Exit;
  End;
  Case V.K Of
    JV_NULL, JV_UNDEF, JV_FUN, JV_NAT : JsAppendS(R, 'null');
    JV_BOOL : If V.N <> 0 Then JsAppendS(R, 'true') Else JsAppendS(R, 'false');
    JV_NUM : If JsIsNaN(V.N) Then JsAppendS(R, 'null') Else JsAppendS(R, JsNumStr(V.N));
    JV_STR :
      Begin
        JsAppendS(R, '"');
        For K := 0 To V.L - 1 Do
        Begin
          Case RdB(V.P + K) Of
            34 : JsAppendS(R, '\"');
            92 : JsAppendS(R, '\\');
            10 : JsAppendS(R, '\n');
            13 : JsAppendS(R, '\r');
            9 : JsAppendS(R, '\t');
          Else
            JsConcat(R, R.P, R.L, V.P + K, 1);
          End;
        End;
        JsAppendS(R, '"');
      End;
    JV_OBJ :
      Begin
        O := Pointer(V.P);
        If O^.IsArr Then
        Begin
          JsAppendS(R, '[');
          For K := 0 To O^.Len - 1 Do
          Begin
            If K > 0 Then JsAppendS(R, ',');
            JsArrGet(O, K, E);
            JsJsonOf(E, R, Depth + 1);
          End;
          JsAppendS(R, ']');
        End
        Else
        Begin
          JsAppendS(R, '{');
          P := O^.Props; First := True;
          While P <> Nil Do
          Begin
            If (P^.V.K <> JV_UNDEF) And (P^.V.K <> JV_FUN) Then
            Begin
              If Not First Then JsAppendS(R, ',');
              First := False;
              JvStrAL(E, P^.P, P^.L);
              JsJsonOf(E, R, Depth + 1);
              JsAppendS(R, ':');
              JsJsonOf(P^.V, R, Depth + 1);
            End;
            P := P^.Next;
          End;
          JsAppendS(R, '}');
        End;
      End;
  Else
    JsAppendS(R, '{}');
  End;
End;

{ ---------------- execution de code (chaines) ---------------- }

{ texte (A, L) : analyse et execution dans la portee globale ; Last :
  valeur de la derniere expression (console, eval) ; faux si erreur }
Function JsRunCode(A, L, Line0 : LongInt; Var ThisV : TJV; Var Last : TJV) : Boolean;
Var Prog, S : PJN; SaveEnv : PJEnv; SaveThis : TJV; SJs, SJl, SJp, SLn, STt, STp, STl, SNl : LongInt;
    STn : Double; STs : String; SNL2 : Boolean;
Begin
  JsRunCode := False;
  JvUndef(Last);
  { l'analyseur est reentrant pour eval() : sauvegarde de son etat }
  SJs := JsSrc; SJl := JsLen; SJp := JsPos; SLn := JsLine;
  STt := JTokT; STp := JTokP; STl := JTokL; STn := JTokN; STs := JTokS; SNl := JTokLine; SNL2 := JTokNL;
  Prog := JParseProgram(A, L, Line0);
  JsSrc := SJs; JsLen := SJl; JsPos := SJp; JsLine := SLn;
  JTokT := STt; JTokP := STp; JTokL := STl; JTokN := STn; JTokS := STs; JTokLine := SNl; JTokNL := SNL2;
  If (Prog = Nil) Or JsErr Then
  Begin
    If JsErr Then
    Begin
      JsLastErr := JsErrMsg + ' (ligne ' + IStr(JsErrLine) + ')';
      JsConsole(JsLastErr, 1);
      Inc(JsErrCount);
      JsErr := False;
    End;
    Exit;
  End;
  SaveEnv := JsEnv; SaveThis := JsThis;
  JsEnv := JsGlobal;
  JsThis := ThisV;
  JsHoist(Prog^.A);
  S := Prog^.A;
  While (S <> Nil) And (JsCtl = JC_NONE) Do
  Begin
    If (S^.T = JN_EXPR) And (S^.Next = Nil) Then JsEval(S^.A, Last)
    Else JsExec(S);
    S := S^.Next;
  End;
  JsEnv := SaveEnv; JsThis := SaveThis;
  JsRunCode := JsCtl <> JC_THROW;
End;

{ ---------------- fonctions globales ---------------- }

Procedure JsTimerAdd(Var F : TJV; Ms : LongInt; Every : Boolean; Var R : TJV);
Var K : LongInt;
Begin
  JvNum(R, 0);
  For K := 0 To JS_MAXTIMERS - 1 Do
    If Not JsTmUsed[K] Then
    Begin
      JsTmUsed[K] := True;
      If Ms < 10 Then Ms := 10;
      JsTmAt[K] := KTicks + Ms;
      If Every Then JsTmEvery[K] := Ms Else JsTmEvery[K] := 0;
      Inc(JsTmNext);
      JsTmId[K] := JsTmNext;
      JsTmFn[K] := F;
      JvNum(R, JsTmNext);
      Exit;
    End;
  JsConsole('Avertissement : trop de minuteurs (' + IStr(JS_MAXTIMERS) + ')', 4);
End;

Procedure JsTimerClear(Id : LongInt);
Var K : LongInt;
Begin
  For K := 0 To JS_MAXTIMERS - 1 Do
    If JsTmUsed[K] And (JsTmId[K] = Id) Then JsTmUsed[K] := False;
End;

{ encodeURIComponent (Comp) / encodeURI : UTF-8 %XX }
Procedure JsEncodeUri(Var S : TJV; Comp : Boolean; Var R : TJV);
Var K, C, U : LongInt; Keep : String;
Begin
  JvStrAL(R, 0, 0);
  If Comp Then Keep := '-_.!~*''()' Else Keep := '-_.!~*''();/?:@&=+$,#';
  For K := 0 To S.L - 1 Do
  Begin
    C := RdB(S.P + K);
    If (Chr(C) In ['A'..'Z', 'a'..'z', '0'..'9']) Or ((C < 128) And (Pos(Chr(C), Keep) > 0)) Then
      JsConcat(R, R.P, R.L, S.P + K, 1)
    Else If C < 128 Then JsAppendS(R, '%' + HexCh(C Shr 4) + HexCh(C And 15))
    Else
    Begin
      U := CpToUni(C);
      If U < $800 Then
        JsAppendS(R, '%' + HexCh((($C0 Or (U Shr 6)) Shr 4) And 15) + HexCh(($C0 Or (U Shr 6)) And 15) +
                     '%' + HexCh((($80 Or (U And 63)) Shr 4) And 15) + HexCh(($80 Or (U And 63)) And 15))
      Else
        JsAppendS(R, '%' + HexCh((($E0 Or (U Shr 12)) Shr 4) And 15) + HexCh(($E0 Or (U Shr 12)) And 15) +
                     '%' + HexCh((($80 Or ((U Shr 6) And 63)) Shr 4) And 15) + HexCh(($80 Or ((U Shr 6) And 63)) And 15) +
                     '%' + HexCh((($80 Or (U And 63)) Shr 4) And 15) + HexCh(($80 Or (U And 63)) And 15));
    End;
  End;
End;

Procedure JsDecodeUri(Var S : TJV; Var R : TJV);
Var K, C, U, N : LongInt; A : LongInt;
Begin
  A := ArAlloc(S.L + 1);
  If A = 0 Then
  Begin
    R := S;
    Exit;
  End;
  K := 0; N := 0;
  While K < S.L Do
  Begin
    C := RdB(S.P + K);
    If (C = 37) And (K + 2 < S.L) Then
    Begin
      C := HexDigit(Chr(RdB(S.P + K + 1))) * 16 + HexDigit(Chr(RdB(S.P + K + 2)));
      K := K + 3;
      If (C And $E0) = $C0 Then
      Begin
        U := C And $1F;
        If (K + 2 < S.L) And (RdB(S.P + K) = 37) Then
        Begin
          U := (U Shl 6) Or ((HexDigit(Chr(RdB(S.P + K + 1))) * 16 + HexDigit(Chr(RdB(S.P + K + 2)))) And 63);
          K := K + 3;
        End;
        C := UniToCp(U);
      End
      Else If (C And $F0) = $E0 Then
      Begin
        U := C And $0F;
        While (K + 2 < S.L) And (RdB(S.P + K) = 37) And
              (((HexDigit(Chr(RdB(S.P + K + 1))) * 16 + HexDigit(Chr(RdB(S.P + K + 2)))) And $C0) = $80) Do
        Begin
          U := (U Shl 6) Or ((HexDigit(Chr(RdB(S.P + K + 1))) * 16 + HexDigit(Chr(RdB(S.P + K + 2)))) And 63);
          K := K + 3;
        End;
        C := UniToCp(U);
      End;
    End
    Else Inc(K);
    WrB(A + N, C);
    Inc(N);
  End;
  JvStrAL(R, A, N);
End;

Procedure JsDateNew(Argc : LongInt; Var R : TJV);
Var O : PJObj; V : TJV; Y, Mo, D, H, Mi, S : LongInt;
Begin
  O := JsNewObj;
  If O = Nil Then Exit;
  O^.Cls := JO_DATE;
  If Argc = 0 Then O^.Num := JsNow
  Else If Argc = 1 Then
  Begin
    JsArg(Argc, 0, V);
    If V.K = JV_NUM Then O^.Num := V.N Else O^.Num := JsNaN;
  End
  Else
  Begin
    Y := JsArgInt(Argc, 0, 1970); Mo := JsArgInt(Argc, 1, 0); D := JsArgInt(Argc, 2, 1);
    H := JsArgInt(Argc, 3, 0); Mi := JsArgInt(Argc, 4, 0); S := JsArgInt(Argc, 5, 0);
    While Mo > 11 Do
    Begin
      Mo := Mo - 12; Inc(Y);
    End;
    O^.Num := (JsDaysFrom1970(Y, Mo + 1, MaxI(1, D)) * 86400.0 + H * 3600.0 + Mi * 60.0 + S) * 1000.0;
  End;
  JvObjV(R, O);
End;

Procedure JsShowAlert(S : String);
Begin
  If JsAlertN < 8 Then
  Begin
    JsAlerts[JsAlertN] := S;
    Inc(JsAlertN);
  End;
End;

Procedure JsCallNative(Id : String; Var ThisV : TJV; Argc : LongInt; Var R : TJV);
Var V, S : TJV; D : Double; K, Rad, C : LongInt; O : PJObj; IsNew : Boolean; T : String; Nn : PNode;
Begin
  JvUndef(R);
  IsNew := (ThisV.K = JV_STR) And JsSameS(ThisV.P, ThisV.L, 'new');
  If Id = 'alert' Then
  Begin
    JsShowAlert(JsArgP(Argc, 0));
    JsConsole('alert : ' + JsArgP(Argc, 0), 0);
  End
  Else If Id = 'confirm' Then
  Begin
    { boite de message de Windows, maintenant (le script attend la reponse) }
    JvBool(R, MessageBoxA(MainWnd, Z(Copy(JsArgP(Argc, 0), 1, 250)), Z2('Confirmation (page Web)'),
                          MB_YESNO Or MB_ICONQUESTION) = IDYES);
  End
  Else If Id = 'prompt' Then R.K := JV_NULL
  Else If Id = 'parseInt' Then
  Begin
    JsArgStr(Argc, 0, S);
    Rad := JsArgInt(Argc, 1, 10);
    K := 0;
    While (K < S.L) And (RdB(S.P + K) <= 32) Do Inc(K);
    D := 1;
    If (K < S.L) And ((RdB(S.P + K) = 45) Or (RdB(S.P + K) = 43)) Then
    Begin
      If RdB(S.P + K) = 45 Then D := -1;
      Inc(K);
    End;
    If ((Rad = 16) Or (Rad = 0)) And (K + 1 < S.L) And (RdB(S.P + K) = 48) And ((RdB(S.P + K + 1) Or $20) = 120) Then
    Begin
      Rad := 16; K := K + 2;
    End;
    If Rad = 0 Then Rad := 10;
    V.N := 0; C := 0;
    While K < S.L Do
    Begin
      Rad := Rad;
      If Chr(RdB(S.P + K)) In ['0'..'9'] Then T := Chr(RdB(S.P + K))
      Else T := Chr(RdB(S.P + K) Or $20);
      If T[1] In ['0'..'9'] Then C := Ord(T[1]) - 48
      Else If T[1] In ['a'..'z'] Then C := Ord(T[1]) - 87
      Else Break;
      If C >= Rad Then Break;
      V.N := V.N * Rad + C;
      Inc(K);
      Rad := Rad;
    End;
    If (K = 0) Or ((V.N = 0) And Not (Chr(RdB(S.P + MaxI(0, K - 1))) In ['0'..'9', 'a'..'z', 'A'..'Z'])) Then JvNum(R, JsNaN)
    Else JvNum(R, V.N * D);
  End
  Else If Id = 'parseFloat' Then
  Begin
    JsArgStr(Argc, 0, S);
    { prefixe numerique le plus long }
    K := 0;
    While (K < S.L) And (RdB(S.P + K) <= 32) Do Inc(K);
    C := K;
    If (C < S.L) And (RdB(S.P + C) In [43, 45]) Then Inc(C);
    While (C < S.L) And (Chr(RdB(S.P + C)) In ['0'..'9', '.', 'e', 'E']) Do Inc(C);
    JvNum(R, JsParseNum(S.P + K, C - K, False));
  End
  Else If Id = 'isNaN' Then JvBool(R, JsIsNaN(JsArgNum(Argc, 0, JsNaN)))
  Else If Id = 'isFinite' Then
  Begin
    D := JsArgNum(Argc, 0, JsNaN);
    JvBool(R, Not JsIsNaN(D) And (D <> JsInf) And (D <> -JsInf));
  End
  Else If (Id = 'setTimeout') Or (Id = 'setInterval') Then
  Begin
    JsArg(Argc, 0, V);
    JsTimerAdd(V, JsArgInt(Argc, 1, 0), Id = 'setInterval', R);
  End
  Else If (Id = 'clearTimeout') Or (Id = 'clearInterval') Then JsTimerClear(JsArgInt(Argc, 0, 0))
  Else If Id = 'String' Then
  Begin
    If Argc = 0 Then JvStrAL(R, 0, 0) Else JsArgStr(Argc, 0, R);
  End
  Else If Id = 'Number' Then
  Begin
    If Argc = 0 Then JvNum(R, 0) Else JvNum(R, JsArgNum(Argc, 0, 0));
  End
  Else If Id = 'Boolean' Then
  Begin
    JsArg(Argc, 0, V);
    JvBool(R, JsToBool(V));
  End
  Else If Id = 'Array' Then
  Begin
    O := JsNewArr;
    JsArg(Argc, 0, V);
    If (Argc = 1) And (V.K = JV_NUM) Then
    Begin
      JvUndef(S);
      If (V.N > 0) And (V.N < 100000) Then JsArrSet(O, Trunc(V.N) - 1, S);
    End
    Else
      For K := 0 To Argc - 1 Do
      Begin
        JsArg(Argc, K, V);
        JsArrPush(O, V);
      End;
    JsSetResultArr(R, O);
  End
  Else If Id = 'Object' Then
  Begin
    JsArg(Argc, 0, V);
    If V.K = JV_OBJ Then R := V
    Else
    Begin
      O := JsNewObj;
      If O <> Nil Then JvObjV(R, O);
    End;
  End
  Else If Id = 'Date' Then
  Begin
    If IsNew Then JsDateNew(Argc, R)
    Else
    Begin
      JsDateNew(0, V);
      JsToStrV(V, R);
    End;
  End
  Else If (Id = 'Error') Or (Id = 'TypeError') Or (Id = 'RangeError') Or (Id = 'SyntaxError') Or (Id = 'ReferenceError') Then
  Begin
    O := JsNewObj;
    If O <> Nil Then
    Begin
      O^.Cls := JO_ERROR;
      JsArgStr(Argc, 0, V);
      JsSetPropS(O, 'message', V);
      JvStr(V, Id);
      JsSetPropS(O, 'name', V);
      JvObjV(R, O);
    End;
  End
  Else If Id = 'Image' Then
  Begin
    { new Image(largeur, hauteur) : element <img> hors du document }
    R.K := JV_NULL;
    Nn := NewNode(NODE_ELEM);
    If Nn <> Nil Then
    Begin
      Nn^.Name := 'img';
      Nn^.Tag := TagOf('img');
      If Argc > 0 Then JsSetAttrS(Nn, 'width', JsIntStr(JsArgNum(Argc, 0, 0)));
      If Argc > 1 Then JsSetAttrS(Nn, 'height', JsIntStr(JsArgNum(Argc, 1, 0)));
      JvNode(R, Nn);
    End;
  End
  Else If Id = 'encodeURIComponent' Then
  Begin
    JsArgStr(Argc, 0, S);
    JsEncodeUri(S, True, R);
  End
  Else If (Id = 'encodeURI') Or (Id = 'escape') Then
  Begin
    JsArgStr(Argc, 0, S);
    JsEncodeUri(S, Id = 'escape', R);
  End
  Else If (Id = 'decodeURIComponent') Or (Id = 'decodeURI') Or (Id = 'unescape') Then
  Begin
    JsArgStr(Argc, 0, S);
    JsDecodeUri(S, R);
  End
  Else If Id = 'eval' Then
  Begin
    JsArg(Argc, 0, V);
    If V.K <> JV_STR Then R := V
    Else
    Begin
      JvUndef(S);
      Dummy := Ord(JsRunCode(V.P, V.L, 1, S, R));
    End;
  End
  Else If Id = 'Promise' Then JvUndef(R)
  Else JsThrowMsg('TypeError: ' + Id + ' n''est pas une fonction');
End;

{ ---------------- proprietes ---------------- }

Function JsIsGlobalFn(A, L : LongInt) : Boolean;
Var S : String;
Begin
  JsIsGlobalFn := False;
  If (L < 4) Or (L > 18) Then Exit;
  S := ArGet(A, L);
  JsIsGlobalFn := (S = 'alert') Or (S = 'confirm') Or (S = 'prompt') Or (S = 'parseInt') Or (S = 'parseFloat') Or
                  (S = 'isNaN') Or (S = 'isFinite') Or (S = 'setTimeout') Or (S = 'setInterval') Or
                  (S = 'clearTimeout') Or (S = 'clearInterval') Or (S = 'String') Or (S = 'Number') Or
                  (S = 'Boolean') Or (S = 'Array') Or (S = 'Object') Or (S = 'Date') Or (S = 'Error') Or
                  (S = 'TypeError') Or (S = 'RangeError') Or (S = 'SyntaxError') Or (S = 'ReferenceError') Or
                  (S = 'encodeURIComponent') Or (S = 'decodeURIComponent') Or (S = 'encodeURI') Or (S = 'decodeURI') Or
                  (S = 'escape') Or (S = 'unescape') Or (S = 'eval') Or (S = 'Promise');
End;

{ proprietes d'un element du DOM }
Procedure JsNodeGet(N : PNode; Nm : String; Var R : TJV);
Var K : LongInt; O : PJObj; C : PNode; V : TJV;
Begin
  JvUndef(R);
  If Nm = 'nodeType' Then
  Begin
    If N^.Kind = NODE_TEXT Then JvNum(R, 3) Else JvNum(R, 1);
  End
  Else If (Nm = 'tagName') Or (Nm = 'nodeName') Then
  Begin
    If N^.Kind = NODE_TEXT Then JvStr(R, '#text') Else JvStr(R, UpStr(N^.Name));
  End
  Else If (Nm = 'textContent') Or (Nm = 'innerText') Or (Nm = 'nodeValue') Or (Nm = 'data') Then JsTextOf(N, R)
  Else If Nm = 'innerHTML' Then
  Begin
    JvStrAL(R, 0, 0);
    JsSerialize(N, False, R);
  End
  Else If Nm = 'outerHTML' Then
  Begin
    JvStrAL(R, 0, 0);
    JsSerialize(N, True, R);
  End
  Else If Nm = 'id' Then
  Begin
    JsGetAttrV(N, 'id', R);
    If R.K = JV_NULL Then JvStrAL(R, 0, 0);
  End
  Else If Nm = 'className' Then
  Begin
    JsGetAttrV(N, 'class', R);
    If R.K = JV_NULL Then JvStrAL(R, 0, 0);
  End
  Else If Nm = 'parentNode' Then JvNode(R, N^.Parent)
  Else If Nm = 'parentElement' Then JvNode(R, N^.Parent)
  Else If (Nm = 'firstChild') Or (Nm = 'firstElementChild') Then
  Begin
    C := N^.First;
    If Nm = 'firstElementChild' Then
      While (C <> Nil) And (C^.Kind <> NODE_ELEM) Do C := C^.Next;
    JvNode(R, C);
  End
  Else If Nm = 'lastChild' Then JvNode(R, N^.Last)
  Else If (Nm = 'nextSibling') Or (Nm = 'nextElementSibling') Then
  Begin
    C := N^.Next;
    If Nm = 'nextElementSibling' Then
      While (C <> Nil) And (C^.Kind <> NODE_ELEM) Do C := C^.Next;
    JvNode(R, C);
  End
  Else If (Nm = 'childNodes') Or (Nm = 'children') Then
  Begin
    O := JsNewArr;
    C := N^.First;
    While (C <> Nil) And (O <> Nil) Do
    Begin
      If (Nm = 'childNodes') Or (C^.Kind = NODE_ELEM) Then
      Begin
        JvNode(V, C);
        JsArrPush(O, V);
      End;
      C := C^.Next;
    End;
    JsSetResultArr(R, O);
  End
  Else If Nm = 'style' Then
  Begin
    O := JsNewObj;
    If O <> Nil Then
    Begin
      O^.Cls := JO_STYLE; O^.Node := N;
      JvObjV(R, O);
    End;
  End
  Else If Nm = 'classList' Then
  Begin
    O := JsNewObj;
    If O <> Nil Then
    Begin
      O^.Cls := JO_CLASSLIST; O^.Node := N;
      JvObjV(R, O);
    End;
  End
  Else If (Nm = 'value') Or (Nm = 'checked') Or (Nm = 'selectedIndex') Then
  Begin
    K := N^.Aux - 1;
    If (K >= 0) And (K < NCtls) And (CtNode[K] = N) Then
    Begin
      If Nm = 'checked' Then JvBool(R, CtChk[K])
      Else If Nm = 'selectedIndex' Then JvNum(R, CtSel[K])
      Else If CtType[K] = CT_SELECT Then JvStr(R, OptValue(N, CtSel[K]))
      Else JvStr(R, CtVal[K]);
    End
    Else If Nm = 'value' Then
    Begin
      JsGetAttrV(N, 'value', R);
      If R.K = JV_NULL Then JvStrAL(R, 0, 0);
    End
    Else JvBool(R, HasAttr(N, 'checked'));
  End
  Else If (Nm = 'href') Or (Nm = 'src') Or (Nm = 'action') Then
  Begin
    If HasAttr(N, Nm) Then JvStr(R, ResolveUrl(BaseUrl, GetAttr(N, Nm))) Else JvStrAL(R, 0, 0);
  End
  Else If (Nm = 'title') Or (Nm = 'alt') Or (Nm = 'name') Or (Nm = 'type') Or (Nm = 'lang') Or (Nm = 'dir') Or
          (Nm = 'method') Or (Nm = 'target') Or (Nm = 'rel') Or (Nm = 'placeholder') Then
  Begin
    JsGetAttrV(N, Nm, R);
    If R.K = JV_NULL Then JvStrAL(R, 0, 0);
  End
  Else If ((Nm = 'width') Or (Nm = 'height')) And (N^.Tag In [TAG_IMG, TAG_CANVAS]) Then
    JvNum(R, SVal(GetAttr(N, Nm), 0))
  Else If Nm = 'disabled' Then JvBool(R, HasAttr(N, 'disabled'))
  Else If (Nm = 'offsetWidth') Or (Nm = 'clientWidth') Or (Nm = 'scrollWidth') Then JvNum(R, JsViewW)
  Else If (Nm = 'offsetHeight') Or (Nm = 'clientHeight') Or (Nm = 'scrollHeight') Then JvNum(R, 20)
  Else If (Nm = 'offsetLeft') Or (Nm = 'offsetTop') Or (Nm = 'scrollTop') Or (Nm = 'scrollLeft') Then JvNum(R, 0)
  Else If (Nm = 'length') And (N^.Tag = TAG_SELECT) Then JvNum(R, OptCount(N))
  Else If (Copy(Nm, 1, 2) = 'on') And HasAttr(N, Nm) Then JsGetAttrV(N, Nm, R)
  Else If Nm = 'ownerDocument' Then JvObjV(R, JsDocObj);
End;

Procedure JsNodeSet(N : PNode; Nm : String; Var V : TJV);
Var K : LongInt; S : TJV;
Begin
  If (Nm = 'innerHTML') Or (Nm = 'outerHTML') Then
  Begin
    JsToStrV(V, S);
    If Nm = 'innerHTML' Then
    Begin
      JsClearChildren(N);
      JsParseInto(N, Nil, S.P, S.L);
    End
    Else If N^.Parent <> Nil Then
    Begin
      JsParseInto(N^.Parent, N, S.P, S.L);
      JsDetach(N);
    End;
  End
  Else If (Nm = 'textContent') Or (Nm = 'innerText') Or (Nm = 'nodeValue') Or (Nm = 'data') Then
  Begin
    JsToStrV(V, S);
    If N^.Kind = NODE_TEXT Then
    Begin
      N^.Txt := S.P; N^.TLen := S.L;
    End
    Else
    Begin
      JsClearChildren(N);
      AppendChild(N, NewNode(NODE_TEXT));
      If N^.Last <> Nil Then
      Begin
        N^.Last^.Txt := S.P; N^.Last^.TLen := S.L;
      End;
    End;
    JsDirty := True;
  End
  Else If Nm = 'id' Then
  Begin
    JsToStrV(V, S);
    JsSetAttr(N, 'id', S.P, S.L);
  End
  Else If Nm = 'className' Then
  Begin
    JsToStrV(V, S);
    JsSetAttr(N, 'class', S.P, S.L);
  End
  Else If (Nm = 'value') Or (Nm = 'checked') Or (Nm = 'selectedIndex') Then
  Begin
    K := N^.Aux - 1;
    If (K >= 0) And (K < NCtls) And (CtNode[K] = N) Then
    Begin
      If Nm = 'checked' Then CtChk[K] := JsToBool(V)
      Else If Nm = 'selectedIndex' Then CtSel[K] := MaxI(0, JsToInt(V))
      Else CtVal[K] := JsToPStr(V);
      JsDirty := True;
    End
    Else
    Begin
      JsToStrV(V, S);
      JsSetAttr(N, Nm, S.P, S.L);
    End;
  End
  Else If Nm = 'disabled' Then
  Begin
    If JsToBool(V) Then JsSetAttrS(N, 'disabled', 'disabled') Else JsRemoveAttr(N, 'disabled');
  End
  Else If Nm = 'style' Then
  Begin
    JsToStrV(V, S);
    JsSetAttr(N, 'style', S.P, S.L);
  End
  Else If (Copy(Nm, 1, 2) = 'on') And ((V.K = JV_FUN) Or (V.K = JV_NAT)) Then
    JsAddListener(N, Copy(Nm, 3, 15), V)
  Else If (Copy(Nm, 1, 2) = 'on') And (V.K = JV_STR) Then JsSetAttr(N, Nm, V.P, V.L)
  Else If (Nm = 'href') Or (Nm = 'src') Or (Nm = 'title') Or (Nm = 'alt') Or (Nm = 'name') Or (Nm = 'type') Or
          (Nm = 'action') Or (Nm = 'method') Or (Nm = 'target') Or (Nm = 'placeholder') Or
          (((Nm = 'width') Or (Nm = 'height')) And (N^.Tag In [TAG_IMG, TAG_CANVAS])) Then
  Begin
    JsToStrV(V, S);
    JsSetAttr(N, Nm, S.P, S.L);
    If Nm = 'src' Then JsRescan := True;
  End;
End;

{ location : parties de l'adresse }
Procedure JsLocGet(Nm : String; Var R : TJV);
Var U, H : String; K : LongInt;
Begin
  U := JsPageUrl;
  If Nm = 'href' Then JvStr(R, U)
  Else If Nm = 'protocol' Then
  Begin
    If Pos(':', U) > 0 Then JvStr(R, Copy(U, 1, Pos(':', U))) Else JvStr(R, '');
  End
  Else If (Nm = 'host') Or (Nm = 'hostname') Or (Nm = 'origin') Or (Nm = 'pathname') Or (Nm = 'port') Then
  Begin
    H := '';
    If Pos('://', U) > 0 Then H := Copy(U, Pos('://', U) + 3, 255);
    K := Pos('/', H);
    If Nm = 'pathname' Then
    Begin
      If K > 0 Then H := Copy(H, K, 255) Else H := '/';
      If Pos('?', H) > 0 Then H := Copy(H, 1, Pos('?', H) - 1);
      If Pos('#', H) > 0 Then H := Copy(H, 1, Pos('#', H) - 1);
      JvStr(R, H);
      Exit;
    End;
    If K > 0 Then H := Copy(H, 1, K - 1);
    If Nm = 'hostname' Then
    Begin
      If Pos(':', H) > 0 Then H := Copy(H, 1, Pos(':', H) - 1);
    End
    Else If Nm = 'port' Then
    Begin
      If Pos(':', H) > 0 Then H := Copy(H, Pos(':', H) + 1, 10) Else H := '';
    End
    Else If Nm = 'origin' Then H := Copy(U, 1, Pos('://', U) + 2) + H;
    JvStr(R, H);
  End
  Else If Nm = 'search' Then
  Begin
    H := '';
    If Pos('?', U) > 0 Then H := Copy(U, Pos('?', U), 255);
    If Pos('#', H) > 0 Then H := Copy(H, 1, Pos('#', H) - 1);
    JvStr(R, H);
  End
  Else If Nm = 'hash' Then
  Begin
    If Pos('#', U) > 0 Then JvStr(R, Copy(U, Pos('#', U), 255)) Else JvStr(R, '');
  End
  Else JvUndef(R);
End;

Procedure JsGetMember(Var O : TJV; A, L : LongInt; Var R : TJV);
Var Ob : PJObj; P : PJProp; Nm : String; V : TJV; K : LongInt; Fn : PJFun;
Begin
  JvUndef(R);
  Nm := ArGet(A, MinI(L, 60));
  Case O.K Of
    JV_STR :
      If Nm = 'length' Then JvNum(R, O.L);
    JV_FUN, JV_NAT :
      If Nm = 'length' Then JvNum(R, 0)
      Else If Nm = 'name' Then
      Begin
        If O.K = JV_NAT Then JvStrAL(R, O.P, O.L)
        Else
        Begin
          Fn := Pointer(O.P);
          JvStrAL(R, Fn^.NP, Fn^.NL);
        End;
      End;
    JV_NODE : JsNodeGet(Pointer(O.P), Nm, R);
    JV_OBJ :
      Begin
        Ob := Pointer(O.P);
        If Ob^.IsArr And (Nm = 'length') Then
        Begin
          JvNum(R, Ob^.Len);
          Exit;
        End;
        P := JsFindProp(Ob, A, L);
        If P <> Nil Then
        Begin
          R := P^.V;
          Exit;
        End;
        Case Ob^.Cls Of
          JO_WINDOW :
            If (Nm = 'innerWidth') Or (Nm = 'outerWidth') Then JvNum(R, JsViewW)
            Else If (Nm = 'innerHeight') Or (Nm = 'outerHeight') Then JvNum(R, JsViewH)
            Else If (Nm = 'scrollX') Or (Nm = 'scrollY') Or (Nm = 'pageXOffset') Or (Nm = 'pageYOffset') Then JvNum(R, 0)
            Else If Nm = 'devicePixelRatio' Then JvNum(R, 1)
            Else If JsIsGlobalFn(A, L) Then JvNat(R, A, L);
          JO_DOCUMENT :
            If Nm = 'title' Then JvStr(R, JsPageTitle)
            Else If (Nm = 'URL') Or (Nm = 'documentURI') Then JvStr(R, JsPageUrl)
            Else If Nm = 'location' Then JvObjV(R, JsLocObj)
            Else If Nm = 'cookie' Then JvStr(R, JsDocCookie)
            Else If Nm = 'readyState' Then JvStr(R, 'complete')
            Else If (Nm = 'referrer') Or (Nm = 'lastModified') Then JvStr(R, '')
            Else If Nm = 'domain' Then JsLocGet('hostname', R)
            Else If Nm = 'characterSet' Then JvStr(R, 'UTF-8')
            Else If (Nm = 'documentElement') Or (Nm = 'body') Or (Nm = 'head') Then
            Begin
              { premier element (html), puis body/head s'ils existent }
              V.K := JV_UNDEF;
              If Root <> Nil Then
              Begin
                Ob := JsNewArr;
                If Nm = 'documentElement' Then JsCollect(Root, 0, 'html', Ob, True)
                Else JsCollect(Root, 0, Nm, Ob, True);
                If (Ob <> Nil) And (Ob^.Len > 0) Then JsArrGet(Ob, 0, R)
                Else If Nm <> 'head' Then JvNode(R, Root);
              End;
            End
            Else If (Nm = 'forms') Or (Nm = 'images') Or (Nm = 'links') Or (Nm = 'scripts') Then
            Begin
              Ob := JsNewArr;
              If (Ob <> Nil) And (Root <> Nil) Then
              Begin
                If Nm = 'forms' Then JsCollect(Root, 0, 'form', Ob, False)
                Else If Nm = 'images' Then JsCollect(Root, 0, 'img', Ob, False)
                Else If Nm = 'scripts' Then JsCollect(Root, 0, 'script', Ob, False)
                Else JsCollect(Root, 2, 'a[href]', Ob, False);
              End;
              JsSetResultArr(R, Ob);
            End
            Else If Nm = 'defaultView' Then JvObjV(R, JsWindow);
          JO_LOCATION : JsLocGet(Nm, R);
          JO_NAVIGATOR :
            If Nm = 'userAgent' Then JvStr(R, HTTP_UA)
            Else If Nm = 'appName' Then JvStr(R, 'Netscape')
            Else If Nm = 'appVersion' Then JvStr(R, '4.0 (OS/2)')
            Else If Nm = 'platform' Then JvStr(R, 'OS/2')
            Else If (Nm = 'language') Or (Nm = 'userLanguage') Then JvStr(R, 'fr-CA')
            Else If Nm = 'cookieEnabled' Then JvBool(R, True)
            Else If Nm = 'onLine' Then JvBool(R, True)
            Else If Nm = 'vendor' Then JvStr(R, 'OS/2-0');
          JO_SCREEN :
            If (Nm = 'width') Or (Nm = 'availWidth') Then JvNum(R, JsScreenW)
            Else If (Nm = 'height') Or (Nm = 'availHeight') Then JvNum(R, JsScreenH)
            Else If (Nm = 'colorDepth') Or (Nm = 'pixelDepth') Then JvNum(R, 24);
          JO_HISTORY : If Nm = 'length' Then JvNum(R, 1);
          JO_MATH :
            If Nm = 'PI' Then JvNum(R, 3.14159265358979)
            Else If Nm = 'E' Then JvNum(R, 2.71828182845905)
            Else If Nm = 'LN2' Then JvNum(R, 0.693147180559945)
            Else If Nm = 'LN10' Then JvNum(R, 2.30258509299405)
            Else If Nm = 'SQRT2' Then JvNum(R, 1.4142135623731);
          JO_STYLE : JvStr(R, JsStyleGet(Ob^.Node, JsCssName(Nm)));
          JO_CLASSLIST :
            If Nm = 'length' Then
            Begin
              K := 0;
              Nm := TrimS(GetAttr(Ob^.Node, 'class'));
              While Nm <> '' Do
              Begin
                Inc(K);
                If Pos(' ', Nm) = 0 Then Nm := '' Else Nm := TrimS(Copy(Nm, Pos(' ', Nm) + 1, 255));
              End;
              JvNum(R, K);
            End;
        End;
      End;
  End;
End;

Procedure JsSetMember(Var O : TJV; A, L : LongInt; Var V : TJV);
Var Ob : PJObj; Nm : String; S : TJV; K : LongInt; U : TJV;
Begin
  Nm := ArGet(A, MinI(L, 60));
  Case O.K Of
    JV_NODE : JsNodeSet(Pointer(O.P), Nm, V);
    JV_OBJ :
      Begin
        Ob := Pointer(O.P);
        If Ob^.IsArr And (Nm = 'length') Then
        Begin
          K := JsToInt(V);
          If (K >= 0) And (K < Ob^.Len) Then Ob^.Len := K
          Else If K > Ob^.Len Then
          Begin
            JvUndef(U);
            JsArrSet(Ob, K - 1, U);
          End;
          Exit;
        End;
        Case Ob^.Cls Of
          JO_DOCUMENT :
            If Nm = 'title' Then
            Begin
              JsPageTitle := JsToPStr(V);
              JsTitleSet := True;
              Exit;
            End
            Else If Nm = 'cookie' Then
            Begin
              { "nom=valeur; path=..." : la paire est gardee (session) }
              Nm := JsToPStr(V);
              If Pos(';', Nm) > 0 Then Nm := Copy(Nm, 1, Pos(';', Nm) - 1);
              If JsDocCookie = '' Then JsDocCookie := Nm
              Else If Length(JsDocCookie) + Length(Nm) < 250 Then JsDocCookie := JsDocCookie + '; ' + Nm;
              Exit;
            End
            Else If Nm = 'location' Then
            Begin
              JsNavUrl := JsToPStr(V);
              Exit;
            End;
          JO_WINDOW :
            If Nm = 'location' Then
            Begin
              JsNavUrl := JsToPStr(V);
              Exit;
            End;
          JO_LOCATION :
            Begin
              If Nm = 'href' Then JsNavUrl := JsToPStr(V)
              Else If Nm = 'hash' Then
              Begin
                Nm := JsToPStr(V);
                If Copy(Nm, 1, 1) <> '#' Then Nm := '#' + Nm;
                If Pos('#', JsPageUrl) > 0 Then JsNavUrl := Copy(JsPageUrl, 1, Pos('#', JsPageUrl) - 1) + Nm
                Else JsNavUrl := JsPageUrl + Nm;
              End
              Else If Nm = 'search' Then
              Begin
                Nm := JsToPStr(V);
                If Copy(Nm, 1, 1) <> '?' Then Nm := '?' + Nm;
                If Pos('?', JsPageUrl) > 0 Then JsNavUrl := Copy(JsPageUrl, 1, Pos('?', JsPageUrl) - 1) + Nm
                Else JsNavUrl := JsPageUrl + Nm;
              End;
              Exit;
            End;
          JO_STYLE :
            Begin
              JsStyleSet(Ob^.Node, JsCssName(Nm), JsToPStr(V));
              Exit;
            End;
        End;
        JsSetPropAL(Ob, A, L, V);
      End;
    JV_FUN : ;
  End;
End;

{ ---------------- methodes ---------------- }

{ fonction de rappel (forEach, map, sort...) : F(a, b, c) }
Procedure JsCall3(Var F : TJV; Var A, B, C : TJV; N : LongInt; Var R : TJV);
Var U : TJV;
Begin
  JvUndef(R);
  If (F.K <> JV_FUN) And (F.K <> JV_NAT) Then
  Begin
    JsThrowMsg('TypeError: une fonction est attendue');
    Exit;
  End;
  If Not JsPush(A) Then Exit;
  If (N >= 2) And Not JsPush(B) Then
  Begin
    Dec(JsSp);
    Exit;
  End;
  If N >= 3 Then
    If Not JsPush(C) Then
    Begin
      JsSp := JsSp - 2;
      Exit;
    End;
  JvUndef(U);
  JsCallValue(F, U, MinI(N, 3), R);
  JsSp := JsSp - MinI(N, 3);
End;

Procedure JsStrMethod(Var S : TJV; M : String; Argc : LongInt; Var R : TJV);
Var A, B, T : TJV; I, J, K, N : LongInt; O : PJObj;
Begin
  JvUndef(R);
  If M = 'charAt' Then
  Begin
    I := JsArgInt(Argc, 0, 0);
    If (I >= 0) And (I < S.L) Then JvStrAL(R, S.P + I, 1) Else JvStrAL(R, 0, 0);
  End
  Else If M = 'charCodeAt' Then
  Begin
    I := JsArgInt(Argc, 0, 0);
    If (I >= 0) And (I < S.L) Then JvNum(R, CpToUni(RdB(S.P + I))) Else JvNum(R, JsNaN);
  End
  Else If (M = 'indexOf') Or (M = 'includes') Or (M = 'startsWith') Or (M = 'endsWith') Or (M = 'search') Then
  Begin
    JsArgStr(Argc, 0, A);
    If M = 'startsWith' Then JvBool(R, (A.L <= S.L) And JsSame(S.P, A.L, A.P, A.L))
    Else If M = 'endsWith' Then JvBool(R, (A.L <= S.L) And JsSame(S.P + S.L - A.L, A.L, A.P, A.L))
    Else
    Begin
      I := JsFind(S.P, S.L, A.P, A.L, JsArgInt(Argc, 1, 0));
      If M = 'includes' Then JvBool(R, I >= 0) Else JvNum(R, I);
    End;
  End
  Else If M = 'lastIndexOf' Then
  Begin
    JsArgStr(Argc, 0, A);
    J := -1; I := 0;
    While True Do
    Begin
      I := JsFind(S.P, S.L, A.P, A.L, I);
      If I < 0 Then Break;
      J := I; Inc(I);
    End;
    JvNum(R, J);
  End
  Else If (M = 'substring') Or (M = 'slice') Or (M = 'substr') Then
  Begin
    I := JsArgInt(Argc, 0, 0);
    If M = 'substr' Then
    Begin
      If I < 0 Then I := MaxI(0, S.L + I);
      J := I + JsArgInt(Argc, 1, S.L);
    End
    Else
    Begin
      J := JsArgInt(Argc, 1, S.L);
      If M = 'slice' Then
      Begin
        If I < 0 Then I := MaxI(0, S.L + I);
        If J < 0 Then J := MaxI(0, S.L + J);
      End
      Else
      Begin
        I := MaxI(0, I); J := MaxI(0, J);
        If I > J Then
        Begin
          K := I; I := J; J := K;
        End;
      End;
    End;
    JsSub(S, MinI(I, S.L), MinI(J, S.L), R);
  End
  Else If (M = 'toUpperCase') Or (M = 'toLocaleUpperCase') Then JsCase(S, True, R)
  Else If (M = 'toLowerCase') Or (M = 'toLocaleLowerCase') Then JsCase(S, False, R)
  Else If (M = 'trim') Or (M = 'trimStart') Or (M = 'trimEnd') Then
  Begin
    I := 0; J := S.L;
    If M <> 'trimEnd' Then
      While (I < J) And (RdB(S.P + I) <= 32) Do Inc(I);
    If M <> 'trimStart' Then
      While (J > I) And (RdB(S.P + J - 1) <= 32) Do Dec(J);
    JsSub(S, I, J, R);
  End
  Else If M = 'split' Then
  Begin
    O := JsNewArr;
    JsArg(Argc, 0, A);
    If A.K = JV_UNDEF Then JsArrPush(O, S)
    Else
    Begin
      JsToStrV(A, A);
      N := JsArgInt(Argc, 1, 1000000);
      If A.L = 0 Then
        For I := 0 To S.L - 1 Do
        Begin
          If (O = Nil) Or (O^.Len >= N) Then Break;
          JvStrAL(T, S.P + I, 1);
          JsArrPush(O, T);
        End
      Else
      Begin
        I := 0;
        While (O <> Nil) And (O^.Len < N) And Not JsKill Do
        Begin
          J := JsFind(S.P, S.L, A.P, A.L, I);
          If J < 0 Then
          Begin
            JsSub(S, I, S.L, T);
            JsArrPush(O, T);
            Break;
          End;
          JsSub(S, I, J, T);
          JsArrPush(O, T);
          I := J + A.L;
        End;
      End;
    End;
    JsSetResultArr(R, O);
  End
  Else If (M = 'replace') Or (M = 'replaceAll') Then
  Begin
    JsArgStr(Argc, 0, A);
    JsArg(Argc, 1, B);
    R := S;
    I := 0;
    JvStrAL(R, 0, 0);
    K := 0;
    While Not JsKill Do
    Begin
      J := JsFind(S.P, S.L, A.P, A.L, I);
      If (J < 0) Or (A.L = 0) Then Break;
      If J > I Then JsConcat(R, R.P, R.L, S.P + I, J - I);
      If (B.K = JV_FUN) Or (B.K = JV_NAT) Then
      Begin
        JvStrAL(T, A.P, A.L);
        JsCall3(B, T, T, T, 1, T);
        JsToStrV(T, T);
      End
      Else JsToStrV(B, T);
      JsConcat(R, R.P, R.L, T.P, T.L);
      I := J + A.L;
      Inc(K);
      If M = 'replace' Then Break;
    End;
    If I < S.L Then JsConcat(R, R.P, R.L, S.P + I, S.L - I);
  End
  Else If M = 'repeat' Then
  Begin
    N := JsArgInt(Argc, 0, 0);
    JvStrAL(R, 0, 0);
    If N * S.L > 1000000 Then JsThrowMsg('RangeError: longueur invalide')
    Else
      For I := 1 To N Do JsConcat(R, R.P, R.L, S.P, S.L);
  End
  Else If M = 'concat' Then
  Begin
    R := S;
    For I := 0 To Argc - 1 Do
    Begin
      JsArgStr(Argc, I, T);
      JsConcat(R, R.P, R.L, T.P, T.L);
    End;
  End
  Else If (M = 'padStart') Or (M = 'padEnd') Then
  Begin
    N := JsArgInt(Argc, 0, 0);
    JsArg(Argc, 1, A);
    If A.K = JV_UNDEF Then JvStr(A, ' ') Else JsToStrV(A, A);
    JvStrAL(T, 0, 0);
    While (T.L + S.L < N) And (A.L > 0) And (N < 100000) Do JsConcat(T, T.P, T.L, A.P, MinI(A.L, N - S.L - T.L));
    If M = 'padStart' Then JsConcat(R, T.P, T.L, S.P, S.L) Else JsConcat(R, S.P, S.L, T.P, T.L);
  End
  Else If (M = 'toString') Or (M = 'valueOf') Then R := S
  Else If M = 'localeCompare' Then
  Begin
    JsArgStr(Argc, 0, A);
    I := JsStrCmp(S.P, S.L, A.P, A.L);
    If I < 0 Then JvNum(R, -1) Else If I > 0 Then JvNum(R, 1) Else JvNum(R, 0);
  End
  Else If M = 'match' Then R.K := JV_NULL
  Else JsThrowMsg('TypeError: methode de chaine inconnue : ' + M);
End;

{ tri par fusion (stable) d'un tableau ; comparateur Cmp ou ordre des chaines }
Function JsCmpVals(Var Cmp, A, B : TJV) : LongInt;
Var R, SA, SB : TJV; D : Double;
Begin
  If (A.K = JV_UNDEF) And (B.K = JV_UNDEF) Then JsCmpVals := 0
  Else If A.K = JV_UNDEF Then JsCmpVals := 1
  Else If B.K = JV_UNDEF Then JsCmpVals := -1
  Else If (Cmp.K = JV_FUN) Or (Cmp.K = JV_NAT) Then
  Begin
    JsCall3(Cmp, A, B, B, 2, R);
    D := JsToNum(R);
    If D < 0 Then JsCmpVals := -1 Else If D > 0 Then JsCmpVals := 1 Else JsCmpVals := 0;
  End
  Else
  Begin
    JsToStrV(A, SA); JsToStrV(B, SB);
    JsCmpVals := JsStrCmp(SA.P, SA.L, SB.P, SB.L);
  End;
End;

Procedure JsSortArr(O : PJObj; Var Cmp : TJV);
Var Tmp, W, I, J, K, Lo, Mid, Hi : LongInt; A, B : TJV; Pa, Pb : ^TJV;
Begin
  If O^.Len < 2 Then Exit;
  Tmp := ArAlloc(O^.Len * SizeOf(TJV));
  If Tmp = 0 Then Exit;
  W := 1;
  While W < O^.Len Do
  Begin
    Lo := 0;
    While Lo < O^.Len Do
    Begin
      Mid := MinI(Lo + W, O^.Len); Hi := MinI(Lo + 2 * W, O^.Len);
      I := Lo; J := Mid; K := Lo;
      While (I < Mid) Or (J < Hi) Do
      Begin
        If JsCtl = JC_THROW Then Exit;
        Pa := Pointer(JsElem(O, I)); Pb := Pointer(JsElem(O, J));
        If (J >= Hi) Or ((I < Mid) And (JsCmpVals(Cmp, Pa^, Pb^) <= 0)) Then
        Begin
          MemCopy(LongInt(Pa), Tmp + K * SizeOf(TJV), SizeOf(TJV));
          Inc(I);
        End
        Else
        Begin
          MemCopy(LongInt(Pb), Tmp + K * SizeOf(TJV), SizeOf(TJV));
          Inc(J);
        End;
        Inc(K);
      End;
      Lo := Hi;
    End;
    MemCopy(Tmp, O^.Elems, O^.Len * SizeOf(TJV));
    W := W * 2;
  End;
End;

Procedure JsArrMethod(Var OV : TJV; M : String; Argc : LongInt; Var R : TJV);
Var O, N : PJObj; V, F, E, I2, Acc : TJV; I, J, K, S : LongInt; Pv : ^TJV; D : Double;
Begin
  O := Pointer(OV.P);
  JvUndef(R);
  If M = 'push' Then
  Begin
    For I := 0 To Argc - 1 Do
    Begin
      JsArg(Argc, I, V);
      JsArrPush(O, V);
    End;
    JvNum(R, O^.Len);
  End
  Else If M = 'pop' Then
  Begin
    If O^.Len > 0 Then
    Begin
      JsArrGet(O, O^.Len - 1, R);
      Dec(O^.Len);
    End;
  End
  Else If M = 'shift' Then
  Begin
    If O^.Len > 0 Then
    Begin
      JsArrGet(O, 0, R);
      If O^.Len > 1 Then MemCopy(JsElem(O, 1), JsElem(O, 0), (O^.Len - 1) * SizeOf(TJV));
      Dec(O^.Len);
    End;
  End
  Else If M = 'unshift' Then
  Begin
    JvUndef(V);
    For I := 1 To Argc Do JsArrPush(O, V);
    For I := O^.Len - 1 DownTo Argc Do
    Begin
      Pv := Pointer(JsElem(O, I - Argc));
      JsArrSet(O, I, Pv^);
    End;
    For I := 0 To Argc - 1 Do
    Begin
      JsArg(Argc, I, V);
      JsArrSet(O, I, V);
    End;
    JvNum(R, O^.Len);
  End
  Else If (M = 'join') Or (M = 'toString') Then
  Begin
    JsArg(Argc, 0, V);
    If (M = 'join') And (V.K <> JV_UNDEF) Then JsJoin(O, JsToPStr(V), R) Else JsJoin(O, ',', R);
  End
  Else If (M = 'indexOf') Or (M = 'includes') Or (M = 'lastIndexOf') Then
  Begin
    JsArg(Argc, 0, V);
    K := -1;
    For I := 0 To O^.Len - 1 Do
    Begin
      JsArrGet(O, I, E);
      If JsStrictEq(E, V) Then
      Begin
        K := I;
        If M <> 'lastIndexOf' Then Break;
      End;
    End;
    If M = 'includes' Then JvBool(R, K >= 0) Else JvNum(R, K);
  End
  Else If M = 'slice' Then
  Begin
    I := JsArgInt(Argc, 0, 0); J := JsArgInt(Argc, 1, O^.Len);
    If I < 0 Then I := MaxI(0, O^.Len + I);
    If J < 0 Then J := MaxI(0, O^.Len + J);
    J := MinI(J, O^.Len);
    N := JsNewArr;
    For K := I To J - 1 Do
    Begin
      JsArrGet(O, K, E);
      JsArrPush(N, E);
    End;
    JsSetResultArr(R, N);
  End
  Else If M = 'splice' Then
  Begin
    S := JsArgInt(Argc, 0, 0);
    If S < 0 Then S := MaxI(0, O^.Len + S);
    S := MinI(S, O^.Len);
    K := MinI(MaxI(0, JsArgInt(Argc, 1, O^.Len - S)), O^.Len - S);
    N := JsNewArr;
    For I := S To S + K - 1 Do
    Begin
      JsArrGet(O, I, E);
      JsArrPush(N, E);
    End;
    { nouveau contenu : debut + elements inseres + fin }
    F.K := 0;
    I2.K := 0;
    Acc.K := 0;
    E.K := 0;
    J := Argc - 2;
    If J < 0 Then J := 0;
    { copie de la fin }
    D := O^.Len - S - K;
    V.K := 0;
    If (J <> K) Then
    Begin
      If J > K Then
      Begin
        JvUndef(V);
        For I := 1 To J - K Do JsArrPush(O, V);
        For I := O^.Len - 1 DownTo S + J Do
        Begin
          Pv := Pointer(JsElem(O, I - (J - K)));
          JsArrSet(O, I, Pv^);
        End;
      End
      Else
      Begin
        For I := S + J To O^.Len - (K - J) - 1 Do
        Begin
          Pv := Pointer(JsElem(O, I + (K - J)));
          JsArrSet(O, I, Pv^);
        End;
        O^.Len := O^.Len - (K - J);
      End;
    End;
    For I := 0 To J - 1 Do
    Begin
      JsArg(Argc, I + 2, V);
      JsArrSet(O, S + I, V);
    End;
    JsSetResultArr(R, N);
  End
  Else If M = 'concat' Then
  Begin
    N := JsNewArr;
    For I := 0 To O^.Len - 1 Do
    Begin
      JsArrGet(O, I, E);
      JsArrPush(N, E);
    End;
    For I := 0 To Argc - 1 Do
    Begin
      JsArg(Argc, I, V);
      If (JvArr(V) <> Nil) Then
        For K := 0 To JvLen(V) - 1 Do
        Begin
          JsArrGet(Pointer(V.P), K, E);
          JsArrPush(N, E);
        End
      Else JsArrPush(N, V);
    End;
    JsSetResultArr(R, N);
  End
  Else If M = 'reverse' Then
  Begin
    For I := 0 To O^.Len Div 2 - 1 Do
    Begin
      JsArrGet(O, I, E); JsArrGet(O, O^.Len - 1 - I, V);
      JsArrSet(O, I, V); JsArrSet(O, O^.Len - 1 - I, E);
    End;
    R := OV;
  End
  Else If M = 'sort' Then
  Begin
    JsArg(Argc, 0, F);
    JsSortArr(O, F);
    R := OV;
  End
  Else If (M = 'forEach') Or (M = 'map') Or (M = 'filter') Or (M = 'some') Or (M = 'every') Or (M = 'find') Or
          (M = 'findIndex') Then
  Begin
    JsArg(Argc, 0, F);
    N := Nil;
    If (M = 'map') Or (M = 'filter') Then N := JsNewArr;
    If M = 'some' Then JvBool(R, False) Else If M = 'every' Then JvBool(R, True)
    Else If M = 'findIndex' Then JvNum(R, -1);
    For I := 0 To O^.Len - 1 Do
    Begin
      If (JsCtl = JC_THROW) Or (I >= O^.Len) Then Break;
      JsArrGet(O, I, E);
      JvNum(I2, I);
      JsCall3(F, E, I2, OV, 3, V);
      If JsCtl = JC_THROW Then Break;
      If M = 'map' Then JsArrPush(N, V)
      Else If (M = 'filter') And JsToBool(V) Then JsArrPush(N, E)
      Else If (M = 'some') And JsToBool(V) Then
      Begin
        JvBool(R, True);
        Break;
      End
      Else If (M = 'every') And Not JsToBool(V) Then
      Begin
        JvBool(R, False);
        Break;
      End
      Else If (M = 'find') And JsToBool(V) Then
      Begin
        R := E;
        Break;
      End
      Else If (M = 'findIndex') And JsToBool(V) Then
      Begin
        JvNum(R, I);
        Break;
      End;
    End;
    If N <> Nil Then JsSetResultArr(R, N);
  End
  Else If M = 'reduce' Then
  Begin
    JsArg(Argc, 0, F);
    I := 0;
    If Argc >= 2 Then JsArg(Argc, 1, Acc)
    Else If O^.Len > 0 Then
    Begin
      JsArrGet(O, 0, Acc);
      I := 1;
    End
    Else
    Begin
      JsThrowMsg('TypeError: reduce d''un tableau vide sans valeur initiale');
      Exit;
    End;
    While (I < O^.Len) And (JsCtl <> JC_THROW) Do
    Begin
      JsArrGet(O, I, E);
      JvNum(I2, I);
      JsCall3(F, Acc, E, I2, 3, V);
      Acc := V;
      Inc(I);
    End;
    R := Acc;
  End
  Else If M = 'fill' Then
  Begin
    JsArg(Argc, 0, V);
    For I := JsArgInt(Argc, 1, 0) To MinI(O^.Len, JsArgInt(Argc, 2, O^.Len)) - 1 Do JsArrSet(O, I, V);
    R := OV;
  End
  Else If M = 'keys' Then
  Begin
    N := JsNewArr;
    For I := 0 To O^.Len - 1 Do
    Begin
      JvNum(V, I);
      JsArrPush(N, V);
    End;
    JsSetResultArr(R, N);
  End
  Else JsThrowMsg('TypeError: methode de tableau inconnue : ' + M);
End;

Procedure JsDateMethod(O : PJObj; M : String; Argc : LongInt; Var R : TJV);
Var Y, Mo, D, H, Mi, S, Wd : LongInt;
Const
  Mois : Array[0..11] Of String[9] = ('janvier', 'fevrier', 'mars', 'avril', 'mai', 'juin', 'juillet', 'aout',
                                      'septembre', 'octobre', 'novembre', 'decembre');
  Jours : Array[0..6] Of String[8] = ('dimanche', 'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi');
Begin
  JsDateFields(O^.Num, Y, Mo, D, H, Mi, S, Wd);
  If (M = 'getTime') Or (M = 'valueOf') Then JvNum(R, O^.Num)
  Else If (M = 'getFullYear') Or (M = 'getUTCFullYear') Then JvNum(R, Y)
  Else If M = 'getYear' Then JvNum(R, Y - 1900)
  Else If (M = 'getMonth') Or (M = 'getUTCMonth') Then JvNum(R, Mo)
  Else If (M = 'getDate') Or (M = 'getUTCDate') Then JvNum(R, D)
  Else If (M = 'getDay') Or (M = 'getUTCDay') Then JvNum(R, Wd)
  Else If (M = 'getHours') Or (M = 'getUTCHours') Then JvNum(R, H)
  Else If (M = 'getMinutes') Or (M = 'getUTCMinutes') Then JvNum(R, Mi)
  Else If (M = 'getSeconds') Or (M = 'getUTCSeconds') Then JvNum(R, S)
  Else If M = 'getMilliseconds' Then JvNum(R, 0)
  Else If M = 'getTimezoneOffset' Then JvNum(R, 0)
  Else If M = 'setTime' Then
  Begin
    O^.Num := JsArgNum(Argc, 0, 0);
    JvNum(R, O^.Num);
  End
  Else If (M = 'toLocaleDateString') Or (M = 'toDateString') Then JvStr(R, Jours[Wd] + ' ' + IStr(D) + ' ' + Mois[Mo] + ' ' + IStr(Y))
  Else If M = 'toLocaleTimeString' Then JvStr(R, Z2s(H) + ':' + Z2s(Mi) + ':' + Z2s(S))
  Else If (M = 'toISOString') Or (M = 'toJSON') Then
    JvStr(R, IStr(Y) + '-' + Z2s(Mo + 1) + '-' + Z2s(D) + 'T' + Z2s(H) + ':' + Z2s(Mi) + ':' + Z2s(S) + '.000Z')
  Else
    JvStr(R, Jours[Wd] + ' ' + IStr(D) + ' ' + Mois[Mo] + ' ' + IStr(Y) + ' ' + Z2s(H) + ':' + Z2s(Mi) + ':' + Z2s(S));
End;

Procedure JsMathMethod(M : String; Argc : LongInt; Var R : TJV);
Var X, Y : Double; I : LongInt;
Begin
  X := JsArgNum(Argc, 0, JsNaN);
  If M = 'abs' Then JvNum(R, Abs(X))
  Else If M = 'floor' Then
  Begin
    Y := JsFTrunc(X);
    If Y > X Then Y := Y - 1;
    JvNum(R, Y);
  End
  Else If M = 'ceil' Then
  Begin
    Y := JsFTrunc(X);
    If Y < X Then Y := Y + 1;
    JvNum(R, Y);
  End
  Else If M = 'round' Then
  Begin
    Y := JsFTrunc(X + 0.5);
    If Y > X + 0.5 Then Y := Y - 1;
    JvNum(R, Y);
  End
  Else If M = 'trunc' Then JvNum(R, JsFTrunc(X))
  Else If M = 'sign' Then
  Begin
    If X > 0 Then JvNum(R, 1) Else If X < 0 Then JvNum(R, -1) Else JvNum(R, X);
  End
  Else If (M = 'max') Or (M = 'min') Then
  Begin
    If M = 'max' Then Y := -JsInf Else Y := JsInf;
    For I := 0 To Argc - 1 Do
    Begin
      X := JsArgNum(Argc, I, JsNaN);
      If JsIsNaN(X) Then
      Begin
        Y := X;
        Break;
      End;
      If (M = 'max') And (X > Y) Then Y := X;
      If (M = 'min') And (X < Y) Then Y := X;
    End;
    JvNum(R, Y);
  End
  Else If M = 'pow' Then
  Begin
    JvNum(R, X);
    JvNum(JsRet, JsArgNum(Argc, 1, JsNaN));
    JsBinary(20, R, JsRet, R);
  End
  Else If M = 'sqrt' Then
  Begin
    If X < 0 Then JvNum(R, JsNaN) Else JvNum(R, Sqrt(X));
  End
  Else If M = 'random' Then
  Begin
    JsRand := JsRand * 1103515245 + 12345;
    JvNum(R, ((JsRand Shr 8) And $FFFFFF) / 16777216.0);
  End
  Else If M = 'sin' Then JvNum(R, Sin(X))
  Else If M = 'cos' Then JvNum(R, Cos(X))
  Else If M = 'tan' Then JvNum(R, Sin(X) / Cos(X))
  Else If M = 'atan' Then JvNum(R, ArcTan(X))
  Else If M = 'atan2' Then
  Begin
    Y := X; X := JsArgNum(Argc, 1, JsNaN);
    If X > 0 Then JvNum(R, ArcTan(Y / X))
    Else If (X < 0) And (Y >= 0) Then JvNum(R, ArcTan(Y / X) + 3.14159265358979)
    Else If (X < 0) And (Y < 0) Then JvNum(R, ArcTan(Y / X) - 3.14159265358979)
    Else If Y > 0 Then JvNum(R, 1.5707963267949)
    Else If Y < 0 Then JvNum(R, -1.5707963267949)
    Else JvNum(R, 0);
  End
  Else If M = 'exp' Then JvNum(R, Exp(X))
  Else If M = 'log' Then
  Begin
    If X > 0 Then JvNum(R, Ln(X)) Else If X = 0 Then JvNum(R, -JsInf) Else JvNum(R, JsNaN);
  End
  Else JsThrowMsg('TypeError: Math.' + M + ' n''est pas une fonction');
End;

Procedure JsConsoleMethod(M : String; Argc : LongInt; Var R : TJV);
Var S : String; I, Kd : LongInt; V : TJV;
Begin
  JvUndef(R);
  S := '';
  For I := 0 To Argc - 1 Do
  Begin
    JsArg(Argc, I, V);
    If I > 0 Then S := S + ' ';
    S := S + JsInspect(V, 0);
  End;
  If M = 'error' Then Kd := 1 Else If M = 'warn' Then Kd := 4 Else Kd := 0;
  If M = 'clear' Then
  Begin
    JsConN := 0; JsConFirst := 0;
    Inc(JsConGen);
  End
  Else JsConsole(S, Kd);
End;

{ element : methodes du DOM }
Procedure JsNodeMethod(N : PNode; M : String; Argc : LongInt; Var R : TJV);
Var V, W : TJV; C, Ref, Q : PNode; O : PJObj; S : String; K : LongInt;
Begin
  JvUndef(R);
  If M = 'getAttribute' Then JsGetAttrV(N, JsArgP(Argc, 0), R)
  Else If M = 'setAttribute' Then
  Begin
    JsArgStr(Argc, 1, V);
    S := LowStr(JsArgP(Argc, 0));
    If (S = 'value') Or (S = 'checked') Then JsNodeSet(N, S, V) Else JsSetAttr(N, S, V.P, V.L);
  End
  Else If M = 'removeAttribute' Then JsRemoveAttr(N, JsArgP(Argc, 0))
  Else If M = 'hasAttribute' Then JvBool(R, HasAttr(N, LowStr(JsArgP(Argc, 0))))
  Else If (M = 'appendChild') Or (M = 'insertBefore') Or (M = 'append') Or (M = 'prepend') Then
  Begin
    JsArg(Argc, 0, V);
    If V.K = JV_STR Then
    Begin
      { append("texte") }
      C := NewNode(NODE_TEXT);
      If C <> Nil Then
      Begin
        C^.Txt := V.P; C^.TLen := V.L;
        JvNode(V, C);
      End;
    End;
    If V.K <> JV_NODE Then
    Begin
      JsThrowMsg('TypeError: ' + M + ' attend un noeud');
      Exit;
    End;
    C := Pointer(V.P);
    JsDetach(C);
    JsArg(Argc, 1, W);
    Ref := Nil;
    If W.K = JV_NODE Then Ref := Pointer(W.P);
    If (M = 'insertBefore') And (Ref <> Nil) And (Ref^.Parent = N) Then
    Begin
      C^.Parent := N;
      C^.Next := Ref;
      If N^.First = Ref Then N^.First := C
      Else
      Begin
        Q := N^.First;
        While (Q <> Nil) And (Q^.Next <> Ref) Do Q := Q^.Next;
        If Q <> Nil Then Q^.Next := C;
      End;
    End
    Else If (M = 'prepend') And (N^.First <> Nil) Then
    Begin
      C^.Parent := N;
      C^.Next := N^.First;
      N^.First := C;
    End
    Else AppendChild(N, C);
    JsDirty := True; JsRescan := True;
    R := V;
  End
  Else If M = 'removeChild' Then
  Begin
    JsArg(Argc, 0, V);
    If V.K = JV_NODE Then
    Begin
      C := Pointer(V.P);
      If C^.Parent = N Then JsDetach(C);
    End;
    R := V;
  End
  Else If M = 'remove' Then JsDetach(N)
  Else If M = 'replaceChild' Then
  Begin
    JsArg(Argc, 0, V); JsArg(Argc, 1, W);
    If (V.K = JV_NODE) And (W.K = JV_NODE) Then
    Begin
      C := Pointer(V.P); Ref := Pointer(W.P);
      If Ref^.Parent = N Then
      Begin
        JsDetach(C);
        C^.Parent := N; C^.Next := Ref^.Next;
        If N^.First = Ref Then N^.First := C
        Else
        Begin
          Q := N^.First;
          While (Q <> Nil) And (Q^.Next <> Ref) Do Q := Q^.Next;
          If Q <> Nil Then Q^.Next := C;
        End;
        If N^.Last = Ref Then N^.Last := C;
        Ref^.Parent := Nil; Ref^.Next := Nil;
        JsDirty := True; JsRescan := True;
      End;
    End;
    R := W;
  End
  Else If M = 'addEventListener' Then
  Begin
    JsArg(Argc, 1, V);
    JsAddListener(N, LowStr(JsArgP(Argc, 0)), V);
  End
  Else If M = 'removeEventListener' Then
  Begin
    JsArg(Argc, 1, V);
    JsRemoveListener(N, LowStr(JsArgP(Argc, 0)), V);
  End
  Else If (M = 'getElementsByTagName') Or (M = 'getElementsByClassName') Then
  Begin
    O := JsNewArr;
    If O <> Nil Then
      If M = 'getElementsByTagName' Then JsCollect(N, 0, LowStr(JsArgP(Argc, 0)), O, False)
      Else JsCollect(N, 1, JsArgP(Argc, 0), O, False);
    JsSetResultArr(R, O);
  End
  Else If (M = 'querySelector') Or (M = 'querySelectorAll') Then JsQuery(N, JsArgP(Argc, 0), M = 'querySelectorAll', R)
  Else If M = 'getElementById' Then
  Begin
    JsArgStr(Argc, 0, V);
    JvNode(R, JsById(N, V));
  End
  Else If M = 'contains' Then
  Begin
    JsArg(Argc, 0, V);
    JvBool(R, False);
    If V.K = JV_NODE Then
    Begin
      C := Pointer(V.P);
      While C <> Nil Do
      Begin
        If C = N Then
        Begin
          JvBool(R, True);
          Break;
        End;
        C := C^.Parent;
      End;
    End;
  End
  Else If M = 'closest' Then
  Begin
    S := JsSelLast(JsArgP(Argc, 0));
    C := N;
    While (C <> Nil) And Not JsMatchSel(C, S) Do C := C^.Parent;
    JvNode(R, C);
  End
  Else If M = 'matches' Then JvBool(R, JsMatchSel(N, JsSelLast(JsArgP(Argc, 0))))
  Else If M = 'hasChildNodes' Then JvBool(R, N^.First <> Nil)
  Else If M = 'cloneNode' Then
  Begin
    { copie superficielle : meme element, sans enfants (ou avec par HTML) }
    JvStrAL(V, 0, 0);
    JsArg(Argc, 0, W);
    C := NewNode(NODE_ELEM);
    If C <> Nil Then
    Begin
      C^.Tag := N^.Tag; C^.Name := N^.Name; C^.Attr := N^.Attr;
      If JsToBool(W) Then
      Begin
        JsSerialize(N, False, V);
        JsParseInto(C, Nil, V.P, V.L);
      End;
      JvNode(R, C);
    End;
  End
  Else If (M = 'focus') Or (M = 'blur') Or (M = 'scrollIntoView') Or (M = 'select') Then
  Else If (M = 'click') Or (M = 'submit') Or (M = 'reset') Then
  Begin
    { action differee : l'interface la fait apres le script }
    If JsAlertN < 8 Then
    Begin
      JsAlerts[JsAlertN] := #1 + M + #1 + IStr(LongInt(N));
      Inc(JsAlertN);
    End;
  End
  Else If M = 'getBoundingClientRect' Then
  Begin
    O := JsNewObj;
    JvNum(V, 0);
    JsSetPropS(O, 'left', V); JsSetPropS(O, 'top', V); JsSetPropS(O, 'x', V); JsSetPropS(O, 'y', V);
    JvNum(V, JsViewW);
    JsSetPropS(O, 'width', V); JsSetPropS(O, 'right', V);
    JvNum(V, 20);
    JsSetPropS(O, 'height', V); JsSetPropS(O, 'bottom', V);
    JsSetResultArr(R, O);
  End
  Else If M = 'toString' Then JsToStrV(R, R)
  Else JsThrowMsg('TypeError: methode d''element inconnue : ' + M);
End;

Procedure JsCallMethod(Var O : TJV; A, L, Argc : LongInt; Var R : TJV);
Var M, S : String; Ob, N : PJObj; V, W, T : TJV; K, Lp : LongInt; D : Double; P : PJProp; Nn : PNode;
Begin
  JvUndef(R);
  If L = 0 Then M := 'toString' Else M := ArGet(A, MinI(L, 40));
  Case O.K Of
    JV_STR : JsStrMethod(O, M, Argc, R);
    JV_NUM :
      If M = 'toFixed' Then
      Begin
        K := MaxI(0, MinI(10, JsArgInt(Argc, 0, 0)));
        D := 1;
        For Lp := 1 To K Do D := D * 10;
        S := JsNumStr(JsFTrunc(Abs(O.N) * D + 0.5) / D);
        If (K > 0) Then
        Begin
          If Pos('.', S) = 0 Then S := S + '.';
          While Length(S) - Pos('.', S) < K Do S := S + '0';
        End;
        If O.N < 0 Then S := '-' + S;
        JvStr(R, S);
      End
      Else If M = 'toString' Then
      Begin
        K := JsArgInt(Argc, 0, 10);
        If (K = 16) Or (K = 2) Or (K = 8) Then
        Begin
          S := '';
          D := JsFTrunc(Abs(O.N));
          If D = 0 Then S := '0';
          While (D >= 1) And (Length(S) < 64) Do
          Begin
            S := HexCh(Trunc(D - K * JsFTrunc(D / K))) + S;
            D := JsFTrunc(D / K);
          End;
          If O.N < 0 Then S := '-' + S;
          JvStr(R, LowStr(S));
        End
        Else JvStr(R, JsNumStr(O.N));
      End
      Else If M = 'valueOf' Then R := O
      Else If M = 'toLocaleString' Then JvStr(R, JsNumStr(O.N))
      Else JsThrowMsg('TypeError: methode de nombre inconnue : ' + M);
    JV_BOOL : JsToStrV(O, R);
    JV_NODE : JsNodeMethod(Pointer(O.P), M, Argc, R);
    JV_FUN, JV_NAT :
      If (M = 'call') Or (M = 'apply') Then
      Begin
        { f.call(this, a, b) / f.apply(this, [a, b]) : arguments recopies plus haut sur la pile }
        JsArg(Argc, 0, T);
        K := 0;
        If M = 'call' Then
        Begin
          For K := 1 To Argc - 1 Do
          Begin
            JsArg(Argc, K, V);
            Dummy := Ord(JsPush(V));
          End;
          K := MaxI(0, Argc - 1);
        End
        Else
        Begin
          JsArg(Argc, 1, W);
          If (JvArr(W) <> Nil) Then
          Begin
            For K := 0 To JvLen(W) - 1 Do
            Begin
              JsArrGet(Pointer(W.P), K, V);
              Dummy := Ord(JsPush(V));
            End;
            K := JvLen(W);
          End
          Else K := 0;
        End;
        JsCallValue(O, T, K, R);
        JsSp := JsSp - K;
      End
      Else If O.K = JV_NAT Then
      Begin
        { methodes statiques : Array.isArray, Object.keys, String.fromCharCode, Date.now... }
        S := ArGet(O.P, O.L);
        If (S = 'Array') And (M = 'isArray') Then
        Begin
          JsArg(Argc, 0, V);
          JvBool(R, (JvArr(V) <> Nil));
        End
        Else If (S = 'Array') And (M = 'from') Then
        Begin
          JsArg(Argc, 0, V);
          N := JsNewArr;
          If (JvArr(V) <> Nil) Then
            For K := 0 To JvLen(V) - 1 Do
            Begin
              JsArrGet(Pointer(V.P), K, W);
              JsArrPush(N, W);
            End
          Else If V.K = JV_STR Then
            For K := 0 To V.L - 1 Do
            Begin
              JvStrAL(W, V.P + K, 1);
              JsArrPush(N, W);
            End;
          JsSetResultArr(R, N);
        End
        Else If (S = 'Object') And ((M = 'keys') Or (M = 'values') Or (M = 'entries')) Then
        Begin
          JsArg(Argc, 0, V);
          N := JsNewArr;
          If V.K = JV_OBJ Then
          Begin
            Ob := Pointer(V.P);
            If Ob^.IsArr Then
              For K := 0 To Ob^.Len - 1 Do
              Begin
                If M = 'values' Then JsArrGet(Ob, K, W) Else JvStr(W, IStr(K));
                JsArrPush(N, W);
              End
            Else
            Begin
              P := Ob^.Props;
              While P <> Nil Do
              Begin
                If M = 'values' Then JsArrPush(N, P^.V)
                Else If M = 'keys' Then
                Begin
                  JvStrAL(W, P^.P, P^.L);
                  JsArrPush(N, W);
                End
                Else
                Begin
                  Ob := JsNewArr;
                  JvStrAL(W, P^.P, P^.L);
                  JsArrPush(Ob, W);
                  JsArrPush(Ob, P^.V);
                  JsSetResultArr(W, Ob);
                  JsArrPush(N, W);
                  Ob := Pointer(V.P);
                End;
                P := P^.Next;
              End;
            End;
          End;
          JsSetResultArr(R, N);
        End
        Else If (S = 'Object') And (M = 'assign') Then
        Begin
          JsArg(Argc, 0, R);
          If R.K = JV_OBJ Then
            For K := 1 To Argc - 1 Do
            Begin
              JsArg(Argc, K, V);
              If V.K = JV_OBJ Then
              Begin
                Ob := Pointer(V.P);
                P := Ob^.Props;
                While P <> Nil Do
                Begin
                  JsSetPropAL(Pointer(R.P), P^.P, P^.L, P^.V);
                  P := P^.Next;
                End;
              End;
            End;
        End
        Else If (S = 'Object') And ((M = 'freeze') Or (M = 'create')) Then
        Begin
          JsArg(Argc, 0, R);
          If (M = 'create') Or (R.K <> JV_OBJ) Then
          Begin
            Ob := JsNewObj;
            If Ob <> Nil Then JvObjV(R, Ob);
          End;
        End
        Else If (S = 'String') And (M = 'fromCharCode') Then
        Begin
          JvStrAL(R, 0, 0);
          For K := 0 To Argc - 1 Do
          Begin
            JvStr(V, Chr(UniToCp(JsArgInt(Argc, K, 32)) And 255));
            JsConcat(R, R.P, R.L, V.P, V.L);
          End;
        End
        Else If (S = 'Date') And (M = 'now') Then JvNum(R, JsNow)
        Else If (S = 'Number') And (M = 'isInteger') Then
        Begin
          JsArg(Argc, 0, V);
          JvBool(R, (V.K = JV_NUM) And (V.N = JsFTrunc(V.N)));
        End
        Else If (S = 'Number') And ((M = 'isNaN') Or (M = 'parseFloat') Or (M = 'parseInt')) Then
          JsCallNative(M, O, Argc, R)
        Else JsThrowMsg('TypeError: ' + S + '.' + M + ' n''est pas une fonction');
      End
      Else If M = 'toString' Then JsToStrV(O, R)
      Else JsThrowMsg('TypeError: methode de fonction inconnue : ' + M);
    JV_OBJ :
      Begin
        Ob := Pointer(O.P);
        If Ob^.IsArr Then
        Begin
          JsArrMethod(O, M, Argc, R);
          Exit;
        End;
        Case Ob^.Cls Of
          JO_DATE : JsDateMethod(Ob, M, Argc, R);
          JO_CONSOLE : JsConsoleMethod(M, Argc, R);
          JO_MATH : JsMathMethod(M, Argc, R);
          JO_JSON :
            If M = 'stringify' Then
            Begin
              JsArg(Argc, 0, V);
              JvStrAL(R, 0, 0);
              If V.K = JV_UNDEF Then JvUndef(R) Else JsJsonOf(V, R, 0);
            End
            Else If M = 'parse' Then
            Begin
              JsArgStr(Argc, 0, V);
              JvStr(W, '(');
              JsConcat(W, W.P, W.L, V.P, V.L);
              JvStr(T, ')');
              JsConcat(W, W.P, W.L, T.P, T.L);
              JvUndef(T);
              If Not JsRunCode(W.P, W.L, 1, T, R) Then
                If JsCtl <> JC_THROW Then JsThrowMsg('SyntaxError: JSON invalide');
            End
            Else JsThrowMsg('TypeError: JSON.' + M + ' n''est pas une fonction');
          JO_DOCUMENT :
            If (M = 'write') Or (M = 'writeln') Then
            Begin
              For K := 0 To Argc - 1 Do
              Begin
                JsArgStr(Argc, K, V);
                If JsWriteL = 0 Then
                Begin
                  JsWriteP := V.P; JsWriteL := V.L;
                End
                Else
                Begin
                  JsConcat(W, JsWriteP, JsWriteL, V.P, V.L);
                  JsWriteP := W.P; JsWriteL := W.L;
                End;
              End;
              If M = 'writeln' Then
              Begin
                JvStr(V, #10);
                JsConcat(W, JsWriteP, JsWriteL, V.P, V.L);
                JsWriteP := W.P; JsWriteL := W.L;
              End;
            End
            Else If M = 'getElementById' Then
            Begin
              JsArgStr(Argc, 0, V);
              JvNode(R, JsById(Root, V));
            End
            Else If (M = 'getElementsByTagName') Or (M = 'getElementsByClassName') Or (M = 'querySelector') Or
                    (M = 'querySelectorAll') Or (M = 'getElementsByName') Then
            Begin
              If Root = Nil Then
              Begin
                R.K := JV_NULL;
                Exit;
              End;
              If M = 'getElementsByName' Then
              Begin
                N := JsNewArr;
                If N <> Nil Then JsCollect(Root, 2, '[name=' + JsArgP(Argc, 0) + ']', N, False);
                JsSetResultArr(R, N);
              End
              Else JsNodeMethod(Root, M, Argc, R);
            End
            Else If (M = 'createElement') Or (M = 'createTextNode') Or (M = 'createDocumentFragment') Then
            Begin
              R.K := JV_NULL;
              If M = 'createTextNode' Then
              Begin
                JsArgStr(Argc, 0, V);
                Nn := NewNode(NODE_TEXT);
                If Nn <> Nil Then
                Begin
                  Nn^.Txt := V.P; Nn^.TLen := V.L;
                  JvNode(R, Nn);
                End;
              End
              Else
              Begin
                If M = 'createDocumentFragment' Then S := 'div' Else S := LowStr(JsArgP(Argc, 0));
                Nn := NewNode(NODE_ELEM);
                If Nn <> Nil Then
                Begin
                  Nn^.Name := Copy(S, 1, 23);
                  Nn^.Tag := TagOf(S);
                  JvNode(R, Nn);
                End;
              End;
            End
            Else If (M = 'addEventListener') Or (M = 'removeEventListener') Then
            Begin
              If Root <> Nil Then JsNodeMethod(Root, M, Argc, R);
            End
            Else If (M = 'open') Or (M = 'close') Or (M = 'hasFocus') Then JvBool(R, True)
            Else JsThrowMsg('TypeError: document.' + M + ' n''est pas une fonction');
          JO_WINDOW :
            If (M = 'addEventListener') Or (M = 'removeEventListener') Then
            Begin
              If Root <> Nil Then JsNodeMethod(Root, M, Argc, R);
            End
            Else If M = 'open' Then
            Begin
              JsNavUrl := JsArgP(Argc, 0);
              R.K := JV_NULL;
            End
            Else If (M = 'scrollTo') Or (M = 'scrollBy') Or (M = 'scroll') Or (M = 'focus') Or (M = 'blur') Or
                    (M = 'close') Or (M = 'print') Or (M = 'moveTo') Or (M = 'resizeTo') Then
            Else If M = 'getComputedStyle' Then
            Begin
              JsArg(Argc, 0, V);
              If V.K = JV_NODE Then JsNodeGet(Pointer(V.P), 'style', R);
            End
            Else JsCallNative(M, O, Argc, R);
          JO_LOCATION :
            If (M = 'reload') Then JsNavUrl := JsPageUrl
            Else If (M = 'assign') Or (M = 'replace') Then JsNavUrl := JsArgP(Argc, 0)
            Else If M = 'toString' Then JvStr(R, JsPageUrl);
          JO_HISTORY :
            If M = 'back' Then JsHistCmd := -1
            Else If M = 'forward' Then JsHistCmd := 1
            Else If M = 'go' Then JsHistCmd := JsArgInt(Argc, 0, 0);
          JO_STYLE :
            If M = 'setProperty' Then JsStyleSet(Ob^.Node, LowStr(JsArgP(Argc, 0)), JsArgP(Argc, 1))
            Else If M = 'getPropertyValue' Then JvStr(R, JsStyleGet(Ob^.Node, LowStr(JsArgP(Argc, 0))))
            Else If M = 'removeProperty' Then JsStyleSet(Ob^.Node, LowStr(JsArgP(Argc, 0)), '');
          JO_CLASSLIST :
            Begin
              S := JsArgP(Argc, 0);
              M := M;
              If M = 'contains' Then JvBool(R, HasClass(Ob^.Node, S))
              Else If (M = 'add') Or (M = 'remove') Or (M = 'toggle') Then
              Begin
                If HasClass(Ob^.Node, S) Then
                Begin
                  If M <> 'add' Then
                  Begin
                    { retirer le mot S }
                    T.P := 0;
                    M := ' ' + GetAttr(Ob^.Node, 'class') + ' ';
                    While Pos(' ' + S + ' ', M) > 0 Do Delete(M, Pos(' ' + S + ' ', M), Length(S) + 1);
                    JsSetAttrS(Ob^.Node, 'class', TrimS(M));
                    JvBool(R, False);
                  End;
                End
                Else If M <> 'remove' Then
                Begin
                  JsSetAttrS(Ob^.Node, 'class', TrimS(GetAttr(Ob^.Node, 'class') + ' ' + S));
                  JvBool(R, True);
                End;
              End;
            End;
          JO_STORAGE :
            If M = 'getItem' Then
            Begin
              JsArgStr(Argc, 0, V);
              P := JsFindProp(Ob, V.P, V.L);
              If P = Nil Then R.K := JV_NULL Else R := P^.V;
            End
            Else If M = 'setItem' Then
            Begin
              JsArgStr(Argc, 0, V);
              JsArgStr(Argc, 1, W);
              JsSetPropAL(Ob, V.P, V.L, W);
            End
            Else If M = 'removeItem' Then
            Begin
              JsArgStr(Argc, 0, V);
              R.K := JV_NULL;
              If JsFindProp(Ob, V.P, V.L) <> Nil Then JsFindProp(Ob, V.P, V.L)^.V := R;
              JvUndef(R);
            End
            Else If M = 'clear' Then Ob^.Props := Nil;
          JO_EVENT :
            If M = 'preventDefault' Then JsPrevent := True;
        Else
          If (M = 'hasOwnProperty') Then
          Begin
            JsArgStr(Argc, 0, V);
            JvBool(R, JsFindProp(Ob, V.P, V.L) <> Nil);
          End
          Else If M = 'toString' Then JsToStrV(O, R)
          Else If M = 'valueOf' Then R := O
          Else JsThrowMsg('TypeError: ' + M + ' n''est pas une fonction');
        End;
      End;
  Else
    JsThrowMsg('TypeError: ' + JsToPStr(O) + '.' + M + ' n''est pas une fonction');
  End;
End;

{ ---------------- initialisation, scripts, evenements, minuteurs ---------------- }

Function JsSingleton(Cls : LongInt; Name : String) : PJObj;
Var O : PJObj; V : TJV;
Begin
  O := JsNewObj;
  If O <> Nil Then
  Begin
    O^.Cls := Cls;
    JvObjV(V, O);
    If (JsWindow <> Nil) And (Name <> '') Then JsSetPropS(JsWindow, Name, V);
  End;
  JsSingleton := O;
End;

Procedure JsDefNat(Name : String);
Var V, N : TJV;
Begin
  JvStr(N, Name);
  JvNat(V, N.P, N.L);
  JsSetPropAL(JsWindow, N.P, N.L, V);
End;

{ nouvelle page : contexte vide (l'arene vient d'etre videe) }
Procedure JsInit;
Var V : TJV; K : LongInt;
Begin
  JsErr := False; JsCtl := JC_NONE; JsKill := False;
  JsSteps := 0; JsDepth := 0; JsSp := 0;
  JsDirty := False; JsNavUrl := ''; JsAlertN := 0; JsWriteP := 0; JsWriteL := 0; JsTitleSet := False;
  JsPrevent := False; JsRescan := False; JsHistCmd := 0;
  JsScriptN := 0; JsFuncN := 0; JsErrCount := 0; JsLastErr := '';
  JsLsN := 0;
  For K := 0 To JS_MAXTIMERS - 1 Do JsTmUsed[K] := False;
  JvUndef(JsThis);
  JsGlobal := JsNewEnv(Nil);
  If JsGlobal <> Nil Then JsGlobal^.IsFunc := True;
  JsEnv := JsGlobal;
  JsWindow := JsNewObj;
  JsReady := (JsGlobal <> Nil) And (JsWindow <> Nil) And (JsStk <> 0);
  If Not JsReady Then Exit;
  JsWindow^.Cls := JO_WINDOW;
  JvObjV(V, JsWindow);
  JsSetPropS(JsWindow, 'window', V);
  JsSetPropS(JsWindow, 'self', V);
  JsSetPropS(JsWindow, 'top', V);
  JsSetPropS(JsWindow, 'parent', V);
  JsSetPropS(JsWindow, 'globalThis', V);
  JsDocObj := JsSingleton(JO_DOCUMENT, 'document');
  JsConObj := JsSingleton(JO_CONSOLE, 'console');
  JsMathObj := JsSingleton(JO_MATH, 'Math');
  JsJsonObj := JsSingleton(JO_JSON, 'JSON');
  JsNavObj := JsSingleton(JO_NAVIGATOR, 'navigator');
  JsLocObj := JsSingleton(JO_LOCATION, 'location');
  JsScrObj := JsSingleton(JO_SCREEN, 'screen');
  JsHistObj := JsSingleton(JO_HISTORY, 'history');
  JsStoreObj := JsSingleton(JO_STORAGE, 'localStorage');
  JvObjV(V, JsStoreObj);
  JsSetPropS(JsWindow, 'sessionStorage', V);
  JsDefNat('alert'); JsDefNat('confirm'); JsDefNat('prompt'); JsDefNat('parseInt'); JsDefNat('parseFloat');
  JsDefNat('isNaN'); JsDefNat('isFinite'); JsDefNat('setTimeout'); JsDefNat('setInterval');
  JsDefNat('clearTimeout'); JsDefNat('clearInterval'); JsDefNat('String'); JsDefNat('Number'); JsDefNat('Boolean');
  JsDefNat('Array'); JsDefNat('Object'); JsDefNat('Image'); JsDefNat('Date'); JsDefNat('Error'); JsDefNat('TypeError');
  JsDefNat('RangeError'); JsDefNat('SyntaxError'); JsDefNat('ReferenceError'); JsDefNat('encodeURIComponent');
  JsDefNat('decodeURIComponent'); JsDefNat('encodeURI'); JsDefNat('decodeURI'); JsDefNat('escape');
  JsDefNat('unescape'); JsDefNat('eval');
  If JsRand = 0 Then JsRand := KTicks Or 1;
End;

{ execution d'un script de la page ; erreurs non capturees -> console }
Procedure JsRunScript(A, L, Line0 : LongInt; Var ThisV : TJV);
Var Last : TJV;
Begin
  If Not JsReady Then Exit;
  Inc(JsScriptN);
  JsSteps := 0; JsCtl := JC_NONE; JsKill := False; JsDepth := 0;
  If Not JsRunCode(A, L, Line0, ThisV, Last) Then
  Begin
    If JsCtl = JC_THROW Then
    Begin
      JsCtl := JC_NONE;
      If JsKill Then JsLastErr := JsAbortMsg
      Else JsLastErr := 'Exception non capturee : ' + JsToPStr(JsExc);
      JsConsole(JsLastErr, 1);
      Inc(JsErrCount);
    End;
  End;
  JsCtl := JC_NONE; JsKill := False;
End;

{ console : evaluation d'une commande, resultat affiche }
Procedure JsConsoleEval(S : String);
Var V, Last, U : TJV;
Begin
  JsConsole(S, 2);
  If Not JsReady Then
  Begin
    JsConsole('JavaScript indisponible (memoire)', 1);
    Exit;
  End;
  JsSteps := 0; JsCtl := JC_NONE; JsKill := False; JsDepth := 0;
  JvStr(V, S);
  JvUndef(U);
  If JsRunCode(V.P, V.L, 1, U, Last) Then JsConsole(JsInspect(Last, 0), 3)
  Else If JsCtl = JC_THROW Then
  Begin
    If JsKill Then JsConsole(JsAbortMsg, 1) Else JsConsole('Uncaught ' + JsToPStr(JsExc), 1);
    Inc(JsErrCount);
  End;
  JsCtl := JC_NONE; JsKill := False;
End;

{ evenement Ev sur N, propage vers les parents : attribut onXXX (code) et
  auditeurs ; vrai si l'action par defaut est annulee }
{ un gestionnaire de Ev existe-t-il sur N ou ses parents ? }
Function JsHasHandler(N : PNode; Ev : String) : Boolean;
Var C : PNode; K, Cnt : LongInt;
Begin
  JsHasHandler := False;
  C := N; Cnt := 0;
  While (C <> Nil) And (Cnt < 64) Do
  Begin
    If (C^.Kind = NODE_ELEM) And (FindAttr(C, 'on' + Ev) <> Nil) Then
    Begin
      JsHasHandler := True;
      Exit;
    End;
    For K := 0 To JsLsN - 1 Do
      If (JsLsNode[K] = C) And (JsLsEv[K] = Ev) Then
      Begin
        JsHasHandler := True;
        Exit;
      End;
    C := C^.Parent;
    Inc(Cnt);
  End;
End;

Function JsFire(N : PNode; Ev : String) : Boolean;
Var C : PNode; K, Cnt : LongInt; Evo : PJObj; EvV, ThisV, R, V : TJV; A : PAttr;
Begin
  JsFire := False;
  If Not JsReady Or (N = Nil) Then Exit;
  If Not JsHasHandler(N, Ev) Then Exit;
  JsPrevent := False;
  Evo := JsNewObj;
  If Evo = Nil Then Exit;
  Evo^.Cls := JO_EVENT; Evo^.Node := N;
  JvStr(V, Ev); JsSetPropS(Evo, 'type', V);
  JvNode(V, N); JsSetPropS(Evo, 'target', V); JsSetPropS(Evo, 'srcElement', V);
  JvObjV(EvV, Evo);
  C := N; Cnt := 0;
  While (C <> Nil) And (Cnt < 64) Do
  Begin
    JvNode(ThisV, C);
    JsSetPropS(Evo, 'currentTarget', ThisV);
    A := FindAttr(C, 'on' + Ev);
    If A <> Nil Then
    Begin
      { code de l'attribut : corps d'une fonction (return false annule) }
      JsSteps := 0; JsCtl := JC_NONE; JsKill := False; JsDepth := 0;
      JvStr(V, 'event');
      JsDeclare(JsGlobal, V.P, V.L, EvV, 0);
      JvStr(V, '(function(){');
      JsConcat(V, V.P, V.L, A^.Val, A^.VLen);
      JvStr(R, #10 + '})()');
      JsConcat(V, V.P, V.L, R.P, R.L);
      If JsRunCode(V.P, V.L, 1, ThisV, R) Then
      Begin
        If (R.K = JV_BOOL) And (R.N = 0) Then JsPrevent := True;
      End
      Else If JsCtl = JC_THROW Then
      Begin
        JsLastErr := 'Exception (on' + Ev + ') : ' + JsToPStr(JsExc);
        JsConsole(JsLastErr, 1);
        Inc(JsErrCount);
      End;
      JsCtl := JC_NONE;
    End;
    For K := 0 To JsLsN - 1 Do
      If (K < JsLsN) And (JsLsNode[K] = C) And (JsLsEv[K] = Ev) Then
      Begin
        JsSteps := 0; JsCtl := JC_NONE; JsKill := False; JsDepth := 0;
        If JsPush(EvV) Then
        Begin
          JsCallValue(JsLsFn[K], ThisV, 1, R);
          Dec(JsSp);
          If (R.K = JV_BOOL) And (R.N = 0) Then JsPrevent := True;
        End;
        If JsCtl = JC_THROW Then
        Begin
          JsLastErr := 'Exception (' + Ev + ') : ' + JsToPStr(JsExc);
          JsConsole(JsLastErr, 1);
          Inc(JsErrCount);
        End;
        JsCtl := JC_NONE;
      End;
    C := C^.Parent;
    Inc(Cnt);
  End;
  JsKill := False;
  JsFire := JsPrevent;
End;

{ minuteurs echus ; vrai si au moins un a ete execute }
Function JsRunTimers : Boolean;
Var K : LongInt; F, U, R : TJV; T : LongInt;
Begin
  JsRunTimers := False;
  If Not JsReady Then Exit;
  T := KTicks;
  For K := 0 To JS_MAXTIMERS - 1 Do
    If JsTmUsed[K] And (T - JsTmAt[K] >= 0) Then
    Begin
      F := JsTmFn[K];
      If JsTmEvery[K] > 0 Then JsTmAt[K] := T + JsTmEvery[K] Else JsTmUsed[K] := False;
      JsSteps := 0; JsCtl := JC_NONE; JsKill := False; JsDepth := 0;
      JvUndef(U);
      If F.K = JV_STR Then JsRunScript(F.P, F.L, 1, U)
      Else
      Begin
        JsCallValue(F, U, 0, R);
        If JsCtl = JC_THROW Then
        Begin
          JsLastErr := 'Exception (minuteur) : ' + JsToPStr(JsExc);
          JsConsole(JsLastErr, 1);
          Inc(JsErrCount);
        End;
        JsCtl := JC_NONE;
      End;
      JsRunTimers := True;
    End;
  JsKill := False;
End;

{ ==================================================================== }
{ Code QR (menu contextuel : "Creer un code QR pour cette page")       }
{ ==================================================================== }
{ Norme ISO/IEC 18004, algorithme de la bibliotheque de reference
  QR-Code-generator de Project Nayuki (licence MIT), comme dans le
  BROWSER.PAS d'origine : mode octet, correction de niveau L, masque
  choisi par les regles de penalite N1 a N4, Reed-Solomon sur GF(256)
  (polynome 11Dh).  L'original s'arretait a la version 5 (un seul bloc,
  106 octets) ; ici les versions 1 a 10 (blocs entrelaces et information
  de version des versions 7 et plus) couvrent toute adresse de 255
  octets (271 au plus en version 10). }

Const
  QR_MAXV = 10;
  QR_MAXS = 57;                            { 17 + 4 * 10 }
  QrEccPerBlock : Array[1..10] Of LongInt = (7, 10, 15, 20, 26, 18, 20, 24, 30, 18);
  QrNumBlocks : Array[1..10] Of LongInt = (1, 1, 1, 1, 1, 2, 2, 2, 2, 4);

Var
  QrSize : LongInt;
  QrMod : Array[0..QR_MAXS * QR_MAXS - 1] Of Byte;    { 1 : module sombre }
  QrFun : Array[0..QR_MAXS * QR_MAXS - 1] Of Byte;    { 1 : motif de fonction }
  QrData : Array[0..400] Of Byte;                     { mots de code de donnees }
  QrAll : Array[0..400] Of Byte;                      { donnees + correction, entrelaces }
  QrGen : Array[0..31] Of Byte;
  QrRem : Array[0..31] Of Byte;
  QrHist : Array[0..6] Of LongInt;

Function QrGet(X, Y : LongInt) : LongInt;
Begin
  QrGet := QrMod[Y * QR_MAXS + X];
End;

Procedure QrSetFun(X, Y, Dark : LongInt);
Begin
  If (X < 0) Or (Y < 0) Or (X >= QrSize) Or (Y >= QrSize) Then Exit;
  QrMod[Y * QR_MAXS + X] := Dark;
  QrFun[Y * QR_MAXS + X] := 1;
End;

Function QrRawModules(V : LongInt) : LongInt;
Var R, Na : LongInt;
Begin
  R := (16 * V + 128) * V + 64;
  If V >= 2 Then
  Begin
    Na := V Div 7 + 2;
    R := R - ((25 * Na - 10) * Na - 55);
    If V >= 7 Then R := R - 36;
  End;
  QrRawModules := R;
End;

Function QrDataCw(V : LongInt) : LongInt;
Begin
  QrDataCw := QrRawModules(V) Div 8 - QrEccPerBlock[V] * QrNumBlocks[V];
End;

{ octets utiles en mode octet (indicateur 4 bits + compteur 8 ou 16 bits) }
Function QrCapacity(V : LongInt) : LongInt;
Begin
  If V <= 9 Then QrCapacity := (QrDataCw(V) * 8 - 12) Div 8
  Else QrCapacity := (QrDataCw(V) * 8 - 20) Div 8;
End;

Function QrMul(X, Y : LongInt) : LongInt;
Var Z, I : LongInt;
Begin
  Z := 0;
  For I := 7 DownTo 0 Do
  Begin
    Z := (Z Shl 1) Xor ((Z Shr 7) * $11D);
    Z := Z Xor (((Y Shr I) And 1) * X);
  End;
  QrMul := Z And 255;
End;

Procedure QrDivisor(Deg : LongInt);
Var I, J, Root : LongInt;
Begin
  For I := 0 To 31 Do QrGen[I] := 0;
  QrGen[Deg - 1] := 1;
  Root := 1;
  For I := 0 To Deg - 1 Do
  Begin
    For J := 0 To Deg - 1 Do
    Begin
      QrGen[J] := QrMul(QrGen[J], Root);
      If J + 1 < Deg Then QrGen[J] := QrGen[J] Xor QrGen[J + 1];
    End;
    Root := QrMul(Root, 2);
  End;
End;

{ reste de la division des donnees QrData[Start..Start+Len-1] }
Procedure QrRemainder(Start, Len, Deg : LongInt);
Var I, J, F : LongInt;
Begin
  For I := 0 To 31 Do QrRem[I] := 0;
  For I := 0 To Len - 1 Do
  Begin
    F := QrData[Start + I] Xor QrRem[0];
    For J := 0 To Deg - 2 Do QrRem[J] := QrRem[J + 1];
    QrRem[Deg - 1] := 0;
    For J := 0 To Deg - 1 Do QrRem[J] := QrRem[J] Xor QrMul(QrGen[J], F);
  End;
End;

Procedure QrFinder(X, Y : LongInt);
Var Dx, Dy, D : LongInt;
Begin
  For Dy := -4 To 4 Do
    For Dx := -4 To 4 Do
    Begin
      D := MaxI(Abs(Dx), Abs(Dy));
      QrSetFun(X + Dx, Y + Dy, Ord((D <> 2) And (D <> 4)));
    End;
End;

Procedure QrAlign(X, Y : LongInt);
Var Dx, Dy : LongInt;
Begin
  For Dy := -2 To 2 Do
    For Dx := -2 To 2 Do
      QrSetFun(X + Dx, Y + Dy, Ord(MaxI(Abs(Dx), Abs(Dy)) <> 1));
End;

{ information de format (niveau L : bits 01) et masque }
Procedure QrFormatBits(Mask : LongInt);
Var Data, Rm, Bits, I : LongInt;
Begin
  Data := (1 Shl 3) Or Mask;
  Rm := Data;
  For I := 1 To 10 Do Rm := (Rm Shl 1) Xor ((Rm Shr 9) * $537);
  Bits := ((Data Shl 10) Or (Rm And $3FF)) Xor $5412;
  For I := 0 To 5 Do QrSetFun(8, I, (Bits Shr I) And 1);
  QrSetFun(8, 7, (Bits Shr 6) And 1);
  QrSetFun(8, 8, (Bits Shr 7) And 1);
  QrSetFun(7, 8, (Bits Shr 8) And 1);
  For I := 9 To 14 Do QrSetFun(14 - I, 8, (Bits Shr I) And 1);
  For I := 0 To 7 Do QrSetFun(QrSize - 1 - I, 8, (Bits Shr I) And 1);
  For I := 8 To 14 Do QrSetFun(8, QrSize - 15 + I, (Bits Shr I) And 1);
  QrSetFun(8, QrSize - 8, 1);
End;

Procedure QrVersionBits(V : LongInt);
Var Rm, Bits, I, A, B, Bit : LongInt;
Begin
  If V < 7 Then Exit;
  Rm := V;
  For I := 1 To 12 Do Rm := (Rm Shl 1) Xor ((Rm Shr 11) * $1F25);
  Bits := (V Shl 12) Or (Rm And $FFF);
  For I := 0 To 17 Do
  Begin
    Bit := (Bits Shr I) And 1;
    A := QrSize - 11 + I Mod 3;
    B := I Div 3;
    QrSetFun(A, B, Bit);
    QrSetFun(B, A, Bit);
  End;
End;

Procedure QrFunctionPatterns(V : LongInt);
Var I, J, Na, Stp, Ps, Last : LongInt; Pos : Array[0..6] Of LongInt;
Begin
  For I := 0 To QrSize - 1 Do
  Begin
    QrSetFun(6, I, Ord(I Mod 2 = 0));
    QrSetFun(I, 6, Ord(I Mod 2 = 0));
  End;
  QrFinder(3, 3);
  QrFinder(QrSize - 4, 3);
  QrFinder(3, QrSize - 4);
  If V >= 2 Then
  Begin
    Na := V Div 7 + 2;
    Stp := ((V * 4 + Na * 2 + 1) Div (Na * 2 - 2)) * 2;
    Pos[0] := 6;
    Ps := V * 4 + 10;
    For I := Na - 1 DownTo 1 Do
    Begin
      Pos[I] := Ps;
      Ps := Ps - Stp;
    End;
    Last := Na - 1;
    For I := 0 To Na - 1 Do
      For J := 0 To Na - 1 Do
        If Not (((I = 0) And (J = 0)) Or ((I = 0) And (J = Last)) Or ((I = Last) And (J = 0))) Then
          QrAlign(Pos[I], Pos[J]);
  End;
  QrFormatBits(0);
  QrVersionBits(V);
End;

{ placement en zigzag des mots de code (QrAll, N octets) }
Procedure QrCodewords(N : LongInt);
Var I, Right, Vert, J, X, Y : LongInt; Up : Boolean;
Begin
  I := 0;
  Right := QrSize - 1;
  While Right >= 1 Do
  Begin
    If Right = 6 Then Right := 5;
    For Vert := 0 To QrSize - 1 Do
      For J := 0 To 1 Do
      Begin
        X := Right - J;
        Up := ((Right + 1) And 2) = 0;
        If Up Then Y := QrSize - 1 - Vert Else Y := Vert;
        If (QrFun[Y * QR_MAXS + X] = 0) And (I < N * 8) Then
        Begin
          QrMod[Y * QR_MAXS + X] := (QrAll[I Shr 3] Shr (7 - (I And 7))) And 1;
          Inc(I);
        End;
      End;
    Right := Right - 2;
  End;
End;

Procedure QrApplyMask(M : LongInt);
Var X, Y : LongInt; Inv : Boolean;
Begin
  For Y := 0 To QrSize - 1 Do
    For X := 0 To QrSize - 1 Do
      If QrFun[Y * QR_MAXS + X] = 0 Then
      Begin
        Case M Of
          0 : Inv := (X + Y) Mod 2 = 0;
          1 : Inv := Y Mod 2 = 0;
          2 : Inv := X Mod 3 = 0;
          3 : Inv := (X + Y) Mod 3 = 0;
          4 : Inv := (X Div 3 + Y Div 2) Mod 2 = 0;
          5 : Inv := (X * Y) Mod 2 + (X * Y) Mod 3 = 0;
          6 : Inv := ((X * Y) Mod 2 + (X * Y) Mod 3) Mod 2 = 0;
        Else
          Inv := ((X + Y) Mod 2 + (X * Y) Mod 3) Mod 2 = 0;
        End;
        If Inv Then QrMod[Y * QR_MAXS + X] := QrMod[Y * QR_MAXS + X] Xor 1;
      End;
End;

Procedure QrAddHist(Run : LongInt);
Var K : LongInt;
Begin
  If QrHist[0] = 0 Then Run := Run + QrSize;
  For K := 6 DownTo 1 Do QrHist[K] := QrHist[K - 1];
  QrHist[0] := Run;
End;

Function QrCountPat : LongInt;
Var N, R : LongInt; Core : Boolean;
Begin
  N := QrHist[1];
  Core := (N > 0) And (QrHist[2] = N) And (QrHist[3] = N * 3) And (QrHist[4] = N) And (QrHist[5] = N);
  R := 0;
  If Core And (QrHist[0] >= N * 4) And (QrHist[6] >= N) Then Inc(R);
  If Core And (QrHist[6] >= N * 4) And (QrHist[0] >= N) Then Inc(R);
  QrCountPat := R;
End;

Function QrTermCount(Color, Run : LongInt) : LongInt;
Begin
  If Color <> 0 Then
  Begin
    QrAddHist(Run);
    Run := 0;
  End;
  Run := Run + QrSize;
  QrAddHist(Run);
  QrTermCount := QrCountPat;
End;

Function QrPenalty : LongInt;
Var R, X, Y, K, Color, Run, Dark, Total, C : LongInt;
Begin
  R := 0;
  { lignes puis colonnes : series de meme couleur, motifs de repere }
  For K := 0 To 1 Do
    For Y := 0 To QrSize - 1 Do
    Begin
      Color := 0; Run := 0;
      For X := 0 To 6 Do QrHist[X] := 0;
      For X := 0 To QrSize - 1 Do
      Begin
        If K = 0 Then C := QrGet(X, Y) Else C := QrGet(Y, X);
        If C = Color Then
        Begin
          Inc(Run);
          If Run = 5 Then R := R + 3
          Else If Run > 5 Then Inc(R);
        End
        Else
        Begin
          QrAddHist(Run);
          If Color = 0 Then R := R + QrCountPat * 40;
          Color := C;
          Run := 1;
        End;
      End;
      R := R + QrTermCount(Color, Run) * 40;
    End;
  { blocs 2 x 2 }
  For Y := 0 To QrSize - 2 Do
    For X := 0 To QrSize - 2 Do
    Begin
      C := QrGet(X, Y);
      If (C = QrGet(X + 1, Y)) And (C = QrGet(X, Y + 1)) And (C = QrGet(X + 1, Y + 1)) Then R := R + 3;
    End;
  { equilibre sombre / clair }
  Dark := 0;
  For Y := 0 To QrSize - 1 Do
    For X := 0 To QrSize - 1 Do Dark := Dark + QrGet(X, Y);
  Total := QrSize * QrSize;
  K := (Abs(Dark * 20 - Total * 10) + Total - 1) Div Total - 1;
  R := R + K * 10;
  QrPenalty := R;
End;

Var QrBits : LongInt;                     { bits deja ecrits dans QrData }

Procedure QrAddBits(Value, Count : LongInt);
Var J : LongInt;
Begin
  For J := Count - 1 DownTo 0 Do
  Begin
    If ((Value Shr J) And 1) <> 0 Then
      QrData[QrBits Shr 3] := QrData[QrBits Shr 3] Or (1 Shl (7 - (QrBits And 7)));
    Inc(QrBits);
  End;
End;

{ code QR de S ; faux si S est trop long (plus de 271 octets) }
Function QrEncode(S : String) : Boolean;
Var V, N, Cap, I, K, Nb, Ecc, Raw, NShort, ShortLen, DatLen, Ofs, L, M, Best, BestP, P : LongInt;
Begin
  QrEncode := False;
  N := Length(S);
  V := 1;
  While (V <= QR_MAXV) And (QrCapacity(V) < N) Do Inc(V);
  If V > QR_MAXV Then Exit;
  QrSize := V * 4 + 17;
  { segment en mode octet, terminaison, octets de bourrage }
  Cap := QrDataCw(V);
  For I := 0 To 400 Do QrData[I] := 0;
  QrBits := 0;
  QrAddBits(4, 4);
  If V <= 9 Then QrAddBits(N, 8) Else QrAddBits(N, 16);
  For I := 1 To N Do QrAddBits(Ord(S[I]), 8);
  QrAddBits(0, MinI(4, Cap * 8 - QrBits));
  QrAddBits(0, (8 - QrBits Mod 8) Mod 8);
  K := $EC;
  While QrBits < Cap * 8 Do
  Begin
    QrAddBits(K, 8);
    K := K Xor ($EC Xor $11);
  End;
  { correction d'erreur par bloc, puis entrelacement }
  Nb := QrNumBlocks[V];
  Ecc := QrEccPerBlock[V];
  Raw := QrRawModules(V) Div 8;
  NShort := Nb - Raw Mod Nb;
  ShortLen := Raw Div Nb - Ecc;
  QrDivisor(Ecc);
  Ofs := 0;
  For I := 0 To Nb - 1 Do
  Begin
    If I < NShort Then DatLen := ShortLen Else DatLen := ShortLen + 1;
    QrRemainder(Ofs, DatLen, Ecc);
    L := I;
    For K := 0 To DatLen - 1 Do
    Begin
      If K = ShortLen Then L := L - NShort;
      QrAll[L] := QrData[Ofs + K];
      L := L + Nb;
    End;
    L := Cap + I;
    For K := 0 To Ecc - 1 Do
    Begin
      QrAll[L] := QrRem[K];
      L := L + Nb;
    End;
    Ofs := Ofs + DatLen;
  End;
  { matrice : motifs, donnees, meilleur masque }
  For I := 0 To QR_MAXS * QR_MAXS - 1 Do
  Begin
    QrMod[I] := 0; QrFun[I] := 0;
  End;
  QrFunctionPatterns(V);
  QrCodewords(Raw);
  Best := 0; BestP := 2147483647;
  For M := 0 To 7 Do
  Begin
    QrApplyMask(M);
    QrFormatBits(M);
    P := QrPenalty;
    If P < BestP Then
    Begin
      BestP := P; Best := M;
    End;
    QrApplyMask(M);
  End;
  QrApplyMask(Best);
  QrFormatBits(Best);
  QrEncode := True;
End;
{ ==================================================================== }
{ Interface de Windows 95 (USER32, GDI32)                               }
{ ==================================================================== }

Const
  TBH = 42;                   { barre d'outils }
  ADH = 30;                   { ligne de l'adresse }
  SBH = 22;                   { barre d'etat }
  SCW = 16;                   { barre de defilement }
  NBTN = 7;
  BT_BACK = 0; BT_FWD = 1; BT_STOP = 2; BT_RELOAD = 3; BT_HOME = 4;
  BT_MARK = 5; BT_SRC = 6;
  FACE = $C0C0C0;             { couleur des boutons de Windows 95 }
  ICON_BYTES = 32 * 32 * 3;   { DIB de 32x32 en 24 bits }
  TIMER_ID = 1;

Type
  TWndCls = Record
    Style, Proc, ClsExtra, WndExtra, Inst, Icon, Cursor, Brush,
    MenuName, ClassName : LongInt;
  End;
  TPaintS = Record
    Hdc, Erase, L, T, R, B : LongInt;
    Rest : Array[0..39] Of Byte;
  End;

Var
  Inst, View, UrlEf, GoBtn, VScroll, MenuBar, MenuView : LongInt;
  UrlOldProc : LongInt;
  CW, CH, VW, VH, ScrollY : LongInt;
  Qmsg : Array[0..7] Of LongInt;
  BtnDown, BtnHover : LongInt;
  StatusText, LinkHover : String;
  CurUrl, PendUrl, PendPost, LoadUrl : String;
  Pending, LoadingPage, LoadingImg, TimerOn, NeedLayout, RefreshTick : LongInt;
  LastLayout, LoadStart : LongInt;
  HistUrl : Array[0..MAX_HIST - 1] Of String;
  HistPos, HistLen, HistMove : LongInt;
  Plain : Boolean;
  SrcMode : Boolean;               { chargement d'une adresse view-source: }
  RawBuf, RawLen : LongInt;       { page telle que recue (sans conversion) }
  QrWnd : LongInt; QrTitle, QrText : String;
  CtxLink : String; CtxElem : PNode; B2Down : Boolean;
  { ressources de la page (feuilles CSS et scripts externes) chargees avant
    la mise en page, dans l'ordre du document }
  ResN, ResNext, LoadingRes : LongInt;
  ResNode : Array[0..63] Of PNode;
  ResKind : Array[0..63] Of Byte;        { 1 CSS, 2 script }
  ResUrl : Array[0..63] Of String;
  { journal reseau (outils de developpement) }
  NetN, FetchT0 : LongInt;
  NetUrl : Array[0..99] Of String;
  NetMeth : Array[0..99] Of String[4];
  NetStat, NetSize, NetMs : Array[0..99] Of LongInt;
  NetType : Array[0..99] Of String[12];
  HoverElem : PNode;
  JsPendingOnload : Boolean;
  FetchU : String;
  { boites de dialogue }
  DlgWnd, DlgEf, DlgLb, DlgMode : LongInt;
  DlgPrompt : String;
  { icones de la barre d'outils : DIB normale et grisee de chaque bouton }
  IconBmi : Array[0..9] Of LongInt;
  IconDib : Array[0..(NBTN + 1) * 2 * ICON_BYTES - 1] Of Byte;
  IconPx : Array[0..32 * 32 - 1] Of LongInt;
  { polices (8x16, 12x24, 16x32), stylo des traits obliques, curseurs }
  Fonts : Array[1..3] Of LongInt;
  CurPen, CurPenC : LongInt;
  CurArrow, CurWait : LongInt;
  Busy : Boolean;

{ --- outils --- }

{ etat des outils de developpement (voir plus bas) }
Const
  DT_INSP = 1; DT_DEBUG = 2; DT_STYLE = 3; DT_CONSOLE = 4; DT_NET = 5;
  DEV_TABH = 24; DEV_ROWH = 16; ID_DEVIN = 40; ID_DEVSB = 41;

Var
  DevOpen, DevPick : Boolean;
  DevWin, DevIn, DevSb, DevH, DevTab, DevInOldProc : LongInt;
  DevSel : PNode;
  DevTop : Array[1..5] Of LongInt;
  DevRowN : LongInt;
  DevRowNode : Array[0..79] Of PNode;
  DevRowX : Array[0..79] Of LongInt;
  DevColN : LongInt;
  DevCol : Array[0..511] Of PNode;
  DevSrcSel, DevScrSel : LongInt;     { feuille et script choisis }
  DevEditLine : LongInt;              { ligne en cours de modification (-1) }
  DevHistN, DevHistPos : LongInt;
  DevHist : Array[0..19] Of String;
  DevTotal : LongInt;                 { lignes de l'onglet (barre de defilement) }
  DevNetSel : LongInt;


Procedure ShowMsg(T, C : String; Fl : LongInt);
Begin
  Dummy := MessageBoxA(MainWnd, Z(T), Z2(C), Fl);
End;

Procedure SetStatus(S : String);
Var Rc : Array[0..3] Of LongInt;
Begin
  If S = StatusText Then Exit;
  StatusText := S;
  Rc[0] := 0; Rc[1] := CH - SBH; Rc[2] := CW; Rc[3] := CH;
  Dummy := InvalidateRect(MainWnd, LongInt(@Rc), 0);
End;

Procedure RedrawToolbar;
Var Rc : Array[0..3] Of LongInt;
Begin
  Rc[0] := 0; Rc[1] := 0; Rc[2] := CW; Rc[3] := TBH;
  Dummy := InvalidateRect(MainWnd, LongInt(@Rc), 0);
End;

Procedure RedrawView;
Begin
  Dummy := InvalidateRect(View, 0, 0);
End;

{ curseur de la souris : sablier pendant le chargement de la page }
Procedure SetBusy(On : Boolean);
Begin
  Busy := On;
  If On Then Dummy := SetCursor(CurWait) Else Dummy := SetCursor(CurArrow);
End;

{ --- icones de la barre d'outils (dessinees par le programme) --- }

Type
  TPoly = Array[0..9] Of LongInt;

Procedure IPx(X, Y, C : LongInt);
Begin
  If (X >= 0) And (X < 32) And (Y >= 0) And (Y < 32) Then IconPx[Y * 32 + X] := C;
End;

Procedure IBar(X1, Y1, X2, Y2, C : LongInt);
Var X, Y : LongInt;
Begin
  For Y := Y1 To Y2 Do
    For X := X1 To X2 Do IPx(X, Y, C);
End;

{ disque plein (Y depuis le haut de l'icone) }
Procedure IDisc(Cx, Cy, R, C : LongInt);
Var X, Y : LongInt;
Begin
  For Y := -R To R Do
    For X := -R To R Do
      If X * X + Y * Y <= R * R + R Then IPx(Cx + X, Cy + Y, C);
End;

{ polygone convexe : remplissage par lignes }
Procedure IPoly(N : LongInt; Var Px, Py : TPoly; C : LongInt);
Var Y, K, J, Xa, Xb, X, Y1, Y2 : LongInt;
Begin
  Y1 := 99; Y2 := -99;
  For K := 0 To N - 1 Do
  Begin
    If Py[K] < Y1 Then Y1 := Py[K];
    If Py[K] > Y2 Then Y2 := Py[K];
  End;
  For Y := Y1 To Y2 Do
  Begin
    Xa := 99; Xb := -99;
    For K := 0 To N - 1 Do
    Begin
      J := (K + 1) Mod N;
      If ((Py[K] <= Y) And (Py[J] >= Y)) Or ((Py[J] <= Y) And (Py[K] >= Y)) Then
      Begin
        If Py[J] = Py[K] Then
        Begin
          If Px[K] < Xa Then Xa := Px[K];
          If Px[J] < Xa Then Xa := Px[J];
          If Px[K] > Xb Then Xb := Px[K];
          If Px[J] > Xb Then Xb := Px[J];
        End
        Else
        Begin
          X := Px[K] + ((Y - Py[K]) * (Px[J] - Px[K])) Div (Py[J] - Py[K]);
          If X < Xa Then Xa := X;
          If X > Xb Then Xb := X;
        End;
      End;
    End;
    For X := Xa To Xb Do IPx(X, Y, C);
  End;
End;

{ contour noir des pels opaques (relief des icones) }
Procedure IOutline;
Var X, Y : LongInt; Tmp : Array[0..32 * 32 - 1] Of LongInt;
Begin
  For X := 0 To 32 * 32 - 1 Do Tmp[X] := IconPx[X];
  For Y := 0 To 31 Do
    For X := 0 To 31 Do
      If Tmp[Y * 32 + X] < 0 Then
        If ((X > 0) And (Tmp[Y * 32 + X - 1] >= 0) And (Tmp[Y * 32 + X - 1] <> 0)) Or
           ((X < 31) And (Tmp[Y * 32 + X + 1] >= 0) And (Tmp[Y * 32 + X + 1] <> 0)) Or
           ((Y > 0) And (Tmp[(Y - 1) * 32 + X] >= 0) And (Tmp[(Y - 1) * 32 + X] <> 0)) Or
           ((Y < 31) And (Tmp[(Y + 1) * 32 + X] >= 0) And (Tmp[(Y + 1) * 32 + X] <> 0)) Then
          IconPx[Y * 32 + X] := 0;
End;

{ dessin de l'icone K (pels -1 : transparents) }
Procedure DrawIcon(K : LongInt);
Var Px, Py : TPoly; I : LongInt;
Begin
  For I := 0 To 32 * 32 - 1 Do IconPx[I] := -1;
  Case K Of
    BT_BACK, BT_FWD :
      Begin
        { fleche verte }
        Px[0] := 3; Py[0] := 15; Px[1] := 15; Py[1] := 4; Px[2] := 15; Py[2] := 10; Px[3] := 28; Py[3] := 10;
        Px[4] := 28; Py[4] := 20; Px[5] := 15; Py[5] := 20; Px[6] := 15; Py[6] := 26;
        If K = BT_FWD Then
          For I := 0 To 6 Do Px[I] := 31 - Px[I];
        IPoly(7, Px, Py, $00A000);
        { reflet }
        If K = BT_BACK Then IBar(15, 11, 27, 12, $60E060) Else IBar(4, 11, 16, 12, $60E060);
      End;
    BT_STOP :
      Begin
        { panneau rouge octogonal }
        Px[0] := 10; Py[0] := 3; Px[1] := 21; Py[1] := 3; Px[2] := 28; Py[2] := 10; Px[3] := 28; Py[3] := 21;
        Px[4] := 21; Py[4] := 28; Px[5] := 10; Py[5] := 28; Px[6] := 3; Py[6] := 21; Px[7] := 3; Py[7] := 10;
        IPoly(8, Px, Py, $D00000);
        IBar(8, 14, 23, 17, $FFFFFF);
      End;
    BT_RELOAD :
      Begin
        { fleche circulaire bleue }
        IDisc(16, 16, 11, $0050C8);
        IDisc(16, 16, 6, -1);
        IBar(17, 3, 28, 15, -1);
        Px[0] := 16; Py[0] := 2; Px[1] := 26; Py[1] := 9; Px[2] := 16; Py[2] := 15;
        IPoly(3, Px, Py, $0050C8);
      End;
    BT_HOME :
      Begin
        { maison : toit rouge, murs jaunes, porte }
        Px[0] := 16; Py[0] := 3; Px[1] := 30; Py[1] := 15; Px[2] := 2; Py[2] := 15;
        IPoly(3, Px, Py, $C00000);
        IBar(6, 15, 26, 28, $F0D060);
        IBar(13, 19, 19, 28, $804000);
        IBar(20, 18, 24, 22, $80C0FF);
      End;
    BT_MARK :
      Begin
        { livre de signets }
        IBar(6, 4, 25, 28, $0040A0);
        IBar(8, 6, 24, 26, $FFFFF0);
        IBar(8, 6, 9, 26, $0040A0);
        Px[0] := 17; Py[0] := 4; Px[1] := 22; Py[1] := 4; Px[2] := 22; Py[2] := 16; Px[3] := 19; Py[3] := 13;
        Px[4] := 17; Py[4] := 16;
        IPoly(5, Px, Py, $E00000);
      End;
    BT_SRC :
      Begin
        { page de source : feuille et balise </> }
        IBar(6, 3, 26, 28, $FFFFFF);
        IBar(22, 3, 26, 7, -1);
        For I := 0 To 3 Do IPx(22 + I, 3 + I, 0);
        IBar(10, 10, 22, 10, $808080);
        IBar(10, 13, 22, 13, $808080);
        Px[0] := 8; Py[0] := 21; Px[1] := 12; Py[1] := 17; Px[2] := 12; Py[2] := 25;
        IPoly(3, Px, Py, $0000C0);
        Px[0] := 24; Py[0] := 21; Px[1] := 20; Py[1] := 17; Px[2] := 20; Py[2] := 25;
        IPoly(3, Px, Py, $0000C0);
      End;
    NBTN :
      Begin
        { globe (chargement) }
        IDisc(16, 16, 13, $2060D0);
        IBar(9, 9, 15, 13, $30A030);
        IBar(17, 18, 24, 23, $30A030);
        IBar(6, 18, 9, 20, $30A030);
      End;
  End;
  IOutline;
End;

{ pel (X, Y depuis le haut) de la DIB A (lignes de bas en haut) }
Procedure DibPut(A, X, Y, C : LongInt);
Var P : LongInt;
Begin
  If (X < 0) Or (Y < 0) Or (X > 31) Or (Y > 31) Then Exit;
  P := A + (31 - Y) * 96 + X * 3;
  IconDib[P] := C And 255; IconDib[P + 1] := (C Shr 8) And 255;
  IconDib[P + 2] := (C Shr 16) And 255;
End;

{ icone K : DIB sur le fond du bouton (Bg) ; la seconde, pour un bouton
  inactif, est gravee en gris et blanc comme dans Windows 95 (le globe
  inactif est simplement assombri) }
Procedure MakeIcon(K, Bg : LongInt);
Var X, Y, C, A, G, L : LongInt;
Begin
  DrawIcon(K);
  A := K * 2 * ICON_BYTES; G := A + ICON_BYTES;
  For Y := 0 To 31 Do
    For X := 0 To 31 Do
    Begin
      C := IconPx[Y * 32 + X];
      If C < 0 Then C := Bg;
      DibPut(A, X, Y, C);
      If K = NBTN Then
        DibPut(G, X, Y, ((C Shr 1) And $7F7F7F))
      Else DibPut(G, X, Y, Bg);
    End;
  If K = NBTN Then Exit;
  For Y := 0 To 31 Do
    For X := 0 To 31 Do
    Begin
      C := IconPx[Y * 32 + X];
      If C >= 0 Then
      Begin
        L := (((C Shr 16) And 255) * 30 + ((C Shr 8) And 255) * 59 + (C And 255) * 11) Div 100;
        If L < 200 Then DibPut(G, X + 1, Y + 1, $FFFFFF);
      End;
    End;
  For Y := 0 To 31 Do
    For X := 0 To 31 Do
    Begin
      C := IconPx[Y * 32 + X];
      If C >= 0 Then
      Begin
        L := (((C Shr 16) And 255) * 30 + ((C Shr 8) And 255) * 59 + (C And 255) * 11) Div 100;
        If L < 200 Then DibPut(G, X, Y, $808080);
      End;
    End;
End;

{ --- dessin (GDI ; couleurs RVB $RRVVBB du moteur, origine en haut a
  gauche, coordonnees inclusives) --- }

Var
  Ps : LongInt;                       { DC du dessin en cours }
  PaintS : TPaintS;
  CurBox : LongInt;                   { police choisie dans le DC }

{ $RRVVBB -> COLORREF ($00BBVVRR) }
Function Cr(C : LongInt) : LongInt;
Begin
  Cr := ((C Shr 16) And $FF) Or (C And $FF00) Or ((C And $FF) Shl 16);
End;

{ debut d'un dessin dans le DC D }
Procedure DrawBegin(D : LongInt);
Begin
  Ps := D;
  CurBox := 0;
  Dummy := SetBkMode(Ps, TRANSPARENT);
End;

{ rectangle plein : ExtTextOutA ETO_OPAQUE (sans pinceau a creer) }
Procedure GBoxF(X1, Y1, X2, Y2, C : LongInt);
Var R : Array[0..3] Of LongInt;
Begin
  If (X2 < X1) Or (Y2 < Y1) Then Exit;
  R[0] := X1; R[1] := Y1; R[2] := X2 + 1; R[3] := Y2 + 1;
  Dummy := SetBkColor(Ps, Cr(C));
  Dummy := ExtTextOutA(Ps, X1, Y1, ETO_OPAQUE, LongInt(@R), 0, 0, 0);
End;

Procedure GBoxO(X1, Y1, X2, Y2, C : LongInt);
Begin
  GBoxF(X1, Y1, X2, Y1, C); GBoxF(X1, Y2, X2, Y2, C);
  GBoxF(X1, Y1, X1, Y2, C); GBoxF(X2, Y1, X2, Y2, C);
End;

{ trait : horizontal ou vertical par rectangle, oblique par MoveToEx et
  LineTo (stylo garde tant que la couleur ne change pas) }
Procedure GLn(X1, Y1, X2, Y2, C : LongInt);
Begin
  If Y1 = Y2 Then GBoxF(MinI(X1, X2), Y1, MaxI(X1, X2), Y1, C)
  Else If X1 = X2 Then GBoxF(X1, MinI(Y1, Y2), X1, MaxI(Y1, Y2), C)
  Else
  Begin
    If (CurPen = 0) Or (CurPenC <> C) Then
    Begin
      If CurPen <> 0 Then Dummy := DeleteObject(CurPen);
      CurPen := CreatePen(0, 1, Cr(C));
      CurPenC := C;
    End;
    Dummy := SelectObject(Ps, CurPen);
    Dummy := MoveToEx(Ps, X1, Y1, 0);
    Dummy := LineTo(Ps, X2, Y2);
    GBoxF(X2, Y2, X2, Y2, C);
  End;
End;

{ relief : saillant ou creux }
Procedure Bevel(X1, Y1, X2, Y2 : LongInt; Raised : Boolean);
Var A, B : LongInt;
Begin
  If Raised Then
  Begin
    A := $FFFFFF; B := $808080;
  End
  Else
  Begin
    A := $808080; B := $FFFFFF;
  End;
  GLn(X1, Y1, X2, Y1, A); GLn(X1, Y1, X1, Y2, A);
  GLn(X1, Y2, X2, Y2, B); GLn(X2, Y1, X2, Y2, B);
End;

{ bouton de Windows 95 : blanc et noir dehors, gris dedans }
Procedure Btn95(X1, Y1, X2, Y2 : LongInt; Down : Boolean);
Begin
  GBoxF(X1, Y1, X2, Y2, FACE);
  If Down Then
  Begin
    GBoxO(X1, Y1, X2, Y2, 0);
    GLn(X1 + 1, Y1 + 1, X2 - 1, Y1 + 1, $808080);
    GLn(X1 + 1, Y1 + 1, X1 + 1, Y2 - 1, $808080);
  End
  Else
  Begin
    GLn(X1, Y1, X2 - 1, Y1, $FFFFFF); GLn(X1, Y1, X1, Y2 - 1, $FFFFFF);
    GLn(X1, Y2, X2, Y2, 0); GLn(X2, Y1, X2, Y2, 0);
    GLn(X1 + 1, Y2 - 1, X2 - 1, Y2 - 1, $808080);
    GLn(X2 - 1, Y1 + 1, X2 - 1, Y2 - 1, $808080);
  End;
End;

{ cadre enfonce des champs : visible aussi sur un fond blanc }
Procedure Sunken(X1, Y1, X2, Y2 : LongInt);
Begin
  GLn(X1, Y1, X2, Y1, $808080); GLn(X1, Y1, X1, Y2, $808080);
  GLn(X1, Y2, X2, Y2, $FFFFFF); GLn(X2, Y1, X2, Y2, $FFFFFF);
  GLn(X1 + 1, Y1 + 1, X2 - 1, Y1 + 1, $404040); GLn(X1 + 1, Y1 + 1, X1 + 1, Y2 - 1, $404040);
  GLn(X1 + 1, Y2 - 1, X2 - 1, Y2 - 1, $E0E0E0); GLn(X2 - 1, Y1 + 1, X2 - 1, Y2 - 1, $E0E0E0);
End;

{ icone K du bouton (Dis : grisee) en X, Y }
Procedure DrawIconAt(X, Y, K : LongInt; Dis : Boolean);
Var A : LongInt;
Begin
  A := K * 2 * ICON_BYTES;
  If Dis Then A := A + ICON_BYTES;
  Dummy := SetDIBitsToDevice(Ps, X, Y, 32, 32, 0, 0, 0, 32, LongInt(@IconDib[A]),
                             LongInt(@IconBmi), DIB_RGB_COLORS);
End;

{ texte : X a gauche, Yt : haut de la ligne }
Procedure TextAt(X, Yt, Scale, Fl, C, A, N : LongInt);
Var Base, W : LongInt;
Begin
  If N <= 0 Then Exit;
  If Scale <> CurBox Then
  Begin
    CurBox := Scale;
    Dummy := SelectObject(Ps, Fonts[Scale]);
  End;
  Dummy := SetTextColor(Ps, Cr(C));
  Dummy := TextOutA(Ps, X, Yt, A, N);
  If (Fl And ST_BOLD) <> 0 Then Dummy := TextOutA(Ps, X + 1, Yt, A, N);
  W := N * CharWs[Scale];
  Base := Yt + (CharHs[Scale] * 3) Div 4;
  If (Fl And ST_UNDER) <> 0 Then GLn(X, Base + 2, X + W - 1, Base + 2, C);
  If (Fl And ST_STRIKE) <> 0 Then
    GLn(X, Base - CharHs[Scale] Div 4, X + W - 1, Base - CharHs[Scale] Div 4, C);
End;

Procedure TextS(X, Yt : LongInt; S : String; C : LongInt);
Begin
  If S = '' Then Exit;
  PutZ(LongInt(@TxtBuf), S);
  TextAt(X, Yt, 1, 0, C, LongInt(@TxtBuf), Length(S));
End;

{ --- controles de formulaire (dessin) --- }

Procedure DrawCtl(K, X, Yt, W, H : LongInt);
Var Yb, M, I : LongInt; S, T : String;
Begin
  Yb := Yt + H - 1;
  Case CtType[K] Of
    CT_TEXT, CT_PASSWORD, CT_TEXTAREA :
      Begin
        GBoxF(X, Yt, X + W - 1, Yb, $FFFFFF);
        Sunken(X, Yt, X + W - 1, Yb);
        S := CtVal[K];
        If CtType[K] = CT_PASSWORD Then
        Begin
          T := '';
          For I := 1 To Length(S) Do T := T + '*';
          S := T;
        End;
        M := (W - 8) Div 8;
        If CtType[K] = CT_TEXTAREA Then
        Begin
          I := 0;
          While (S <> '') And (I * 16 + 20 <= H) Do
          Begin
            TextS(X + 4, Yt + 3 + I * 16, Copy(S, 1, M), 0);
            Delete(S, 1, M);
            Inc(I);
          End;
        End
        Else
        Begin
          If Length(S) > M Then S := Copy(S, Length(S) - M + 1, M);
          TextS(X + 4, Yt + 3, S, 0);
          If K = FocusCtl Then GLn(X + 4 + Length(S) * 8, Yt + 3, X + 4 + Length(S) * 8, Yb - 3, 0);
        End;
        If K = FocusCtl Then GBoxO(X + 1, Yt + 1, X + W - 2, Yb - 1, $000080);
      End;
    CT_CHECK, CT_RADIO :
      Begin
        GBoxF(X, Yt, X + W - 1, Yb, $FFFFFF);
        Sunken(X, Yt, X + W - 1, Yb);
        If CtChk[K] Then
        Begin
          If CtType[K] = CT_RADIO Then GBoxF(X + 4, Yt + 4, X + W - 5, Yb - 4, 0)
          Else
          Begin
            GLn(X + 3, Yt + 3, X + W - 4, Yb - 3, 0); GLn(X + 3, Yb - 3, X + W - 4, Yt + 3, 0);
            GLn(X + 4, Yt + 3, X + W - 3, Yb - 3, 0); GLn(X + 4, Yb - 3, X + W - 3, Yt + 3, 0);
          End;
        End;
      End;
    CT_SELECT :
      Begin
        GBoxF(X, Yt, X + W - 1, Yb, $FFFFFF);
        Sunken(X, Yt, X + W - 1, Yb);
        Btn95(X + W - 18, Yt + 2, X + W - 3, Yb - 2, False);
        For I := 0 To 3 Do GLn(X + W - 14 + I, Yt + 8 + I, X + W - 8 - I, Yt + 8 + I, 0);
        S := OptText(CtNode[K], CtSel[K]);
        TextS(X + 4, Yt + 3, Copy(S, 1, MaxI(0, (W - 26) Div 8)), 0);
        If K = FocusCtl Then GBoxO(X + 1, Yt + 1, X + W - 20, Yb - 1, $000080);
      End;
  Else
    Begin
      { bouton (envoyer, effacer, bouton, image sans image) }
      If (CtType[K] = CT_IMAGE) And (CtImg[K] >= 0) And (ImState[CtImg[K]] = 1) Then Exit;
      Btn95(X, Yt, X + W - 1, Yb, False);
      S := CtlLabel(K);
      TextS(X + (W - Length(S) * 8) Div 2, Yt + (H - 16) Div 2, S, 0);
    End;
  End;
End;

{ --- page (fenetre de vue) --- }

{ morceau d'image : source (Sx, Sy depuis le BAS, Sw x Sh) vers la
  destination (Dx, Dy, Dw x Dh). Avec un masque de transparence, seules
  les suites de pels opaques de chaque ligne sont copiees (le fond
  reste visible, quel que soit le nombre de couleurs de l'ecran). }
Procedure BlitImg(I, Dx, Dy, Dw, Dh, Sx, Sy, Sw, Sh : LongInt);
Var Y, St, Row, Ih, Iw, X, R0, X0, X1, Top, Ly : LongInt;
Begin
  If (Dw <= 0) Or (Dh <= 0) Or (Sw <= 0) Or (Sh <= 0) Then Exit;
  If ImMask[I] = 0 Then
  Begin
    Dummy := StretchDIBits(Ps, Dx, Dy, Dw, Dh, Sx, Sy, Sw, Sh, ImBits[I], ImBmi[I], DIB_RGB_COLORS, SRCCOPY);
    Exit;
  End;
  Iw := ImW[I]; Ih := ImH[I];
  St := ((Iw * 3 + 3) Div 4) * 4;
  Top := Ih - Sy - Sh;                    { premiere ligne source depuis le haut }
  For Y := 0 To Dh - 1 Do
  Begin
    If (Dy + Y < 0) Or (Dy + Y > VH) Then Continue;
    Ly := Top + (Y * Sh) Div Dh;          { ligne source depuis le haut }
    If (Ly < 0) Or (Ly >= Ih) Then Continue;
    Row := ImMask[I] + (Ih - 1 - Ly) * St;
    X := Sx;
    While X < Sx + Sw Do
    Begin
      While (X < Sx + Sw) And (RdB(Row + X * 3) <> 0) Do Inc(X);
      If X >= Sx + Sw Then Break;
      R0 := X;
      While (X < Sx + Sw) And (RdB(Row + X * 3) = 0) Do Inc(X);
      X0 := Dx + ((R0 - Sx) * Dw) Div Sw;
      X1 := Dx + ((X - Sx) * Dw) Div Sw;
      If X1 > X0 Then
        Dummy := StretchDIBits(Ps, X0, Dy + Y, X1 - X0, 1, R0, Ih - 1 - Ly, X - R0, 1, ImBits[I], ImBmi[I],
                               DIB_RGB_COLORS, SRCCOPY);
    End;
  End;
End;

Procedure DrawImageOp(O : POp; X, Yt : LongInt);
Var I, Yb : LongInt; S : String;
Begin
  I := O^.Data;
  Yb := Yt + O^.H - 1;
  If (I >= 0) And (I < NImgs) And (ImState[I] = 1) And (ImBits[I] <> 0) Then
  Begin
    BlitImg(I, X, Yt, O^.W, O^.H, 0, 0, ImW[I], ImH[I]);
    If O^.Link <> 0 Then GBoxO(X, Yt, X + O^.W - 1, Yb, LinkFg);
  End
  Else
  Begin
    { image absente : cadre et texte de remplacement }
    Bevel(X, Yt, X + O^.W - 1, Yb, False);
    If (O^.W > 12) And (O^.H > 12) Then
    Begin
      GBoxF(X + 3, Yt + 4, X + 9, Yt + 10, $C0C0C0);
      GBoxO(X + 3, Yt + 4, X + 9, Yt + 10, $808080);
    End;
    If (O^.Len > 0) And (O^.H >= 16) Then
    Begin
      S := ArGet(O^.Back, O^.Len);
      S := Copy(S, 1, MaxI(0, (O^.W - 14) Div 8));
      PutZ(LongInt(@TxtBuf), S);
      TextAt(X + 12, Yt + (O^.H - 16) Div 2, 1, 0, $404040, LongInt(@TxtBuf), Length(S));
    End;
  End;
End;

{ image de fond : mosaique (repeat, repeat-x, repeat-y) ou une fois,
  decalee par background-position ; seule la partie visible de chaque
  carreau est copiee (sprites CSS) }
Procedure DrawBgOp(O : POp; X, Yt, Rt, Rb : LongInt);
Var I, Iw, Ih, Ox, Oy, Tx, Ty, X0, Y0, Rep, N, Dx0, Dy0, Dx1, Dy1, Bx1, By1 : LongInt;
Begin
  I := O^.Data;
  If (I < 0) Or (I >= NImgs) Or (O^.W <= 0) Or (O^.H <= 0) Then Exit;
  If (ImState[I] <> 1) Or (ImBits[I] = 0) Then Exit;
  Iw := ImW[I]; Ih := ImH[I];
  If (Iw <= 0) Or (Ih <= 0) Then Exit;
  Ox := O^.Color; Oy := O^.Back;
  If Ox <= -1000000 Then Ox := ((O^.W - Iw) * (-1000000 - Ox)) Div 100;
  If Oy <= -1000000 Then Oy := ((O^.H - Ih) * (-1000000 - Oy)) Div 100;
  Rep := O^.Style;
  If Rep = 0 Then Rep := 1;
  Bx1 := X + O^.W; By1 := MinI(Yt + O^.H, Rb + 1);
  X0 := X + Ox; Y0 := Yt + Oy;
  If ((Rep = 1) Or (Rep = 2)) And (X0 > X) Then X0 := X0 - ((X0 - X + Iw - 1) Div Iw) * Iw;
  If ((Rep = 1) Or (Rep = 3)) And (Y0 > Yt) Then Y0 := Y0 - ((Y0 - Yt + Ih - 1) Div Ih) * Ih;
  { carreaux au-dessus de la zone a peindre : sautes }
  If ((Rep = 1) Or (Rep = 3)) And (Y0 + Ih < Rt) Then Y0 := Y0 + ((Rt - Y0) Div Ih) * Ih - Ih;
  { image d'un pel de large repetee en x : etiree (meme rendu) }
  If (Iw = 1) And ((Rep = 1) Or (Rep = 2)) Then
  Begin
    Ty := Y0;
    N := 0;
    Repeat
      Dy0 := MaxI(Ty, MaxI(Yt, Rt)); Dy1 := MinI(Ty + Ih, By1);
      If Dy1 > Dy0 Then
        BlitImg(I, X, Dy0, O^.W, Dy1 - Dy0, 0, Ih - (Dy0 - Ty) - (Dy1 - Dy0), 1, Dy1 - Dy0);
      Ty := Ty + Ih; Inc(N);
    Until (Rep = 2) Or (Ty >= By1) Or (N > 2000);
    Exit;
  End;
  N := 0;
  Ty := Y0;
  Repeat
    Tx := X0;
    Repeat
      Dx0 := MaxI(Tx, X); Dy0 := MaxI(Ty, MaxI(Yt, Rt));
      Dx1 := MinI(Tx + Iw, Bx1); Dy1 := MinI(Ty + Ih, By1);
      If (Dx1 > Dx0) And (Dy1 > Dy0) Then
        BlitImg(I, Dx0, Dy0, Dx1 - Dx0, Dy1 - Dy0, Dx0 - Tx, Ih - (Dy0 - Ty) - (Dy1 - Dy0), Dx1 - Dx0, Dy1 - Dy0);
      Tx := Tx + Iw; Inc(N);
    Until (Rep = 3) Or (Rep = 4) Or (Tx >= Bx1) Or (N > 4000);
    Ty := Ty + Ih;
  Until (Rep = 2) Or (Rep = 4) Or (Ty >= By1) Or (N > 4000);
End;

Procedure PaintView(H : LongInt);
Var O : POp; X, Yt, Yb, Bx0, By0, Bx1, By1, D, Rt, Rb, Clips : LongInt; E : PNode;
Begin
  D := BeginPaint(H, LongInt(@PaintS));
  If D = 0 Then Exit;
  DrawBegin(D);
  Rt := PaintS.T; Rb := PaintS.B;
  If Rb <= Rt Then
  Begin
    Rt := 0; Rb := VH;
  End;
  GBoxF(0, Rt, VW, Rb, PageBg);
  Clips := 0;
  O := OpFirst;
  While O <> Nil Do
  Begin
    X := O^.X;
    Yt := O^.Y - ScrollY;
    Yb := Yt + O^.H - 1;
    { decoupage (overflow: hidden) : toujours traite }
    If O^.Kind = OP_CLIP Then
    Begin
      If Clips < 8 Then Dummy := SaveDC(Ps);
      Inc(Clips);
      Dummy := IntersectClipRect(Ps, X, Yt, X + O^.W, Yt + O^.H);
    End
    Else If O^.Kind = OP_UNCLIP Then
    Begin
      If Clips > 0 Then
      Begin
        Dec(Clips);
        If Clips < 8 Then Dummy := RestoreDC(Ps, -1);
      End;
    End
    Else If (Yt <= Rb) And (Yb >= Rt - 1) And (Yb >= -1) And (Yt <= VH) Then
      Case O^.Kind Of
        OP_TEXT : TextAt(X, Yt, MaxI(1, MinI(3, O^.Size)), O^.Style, MaxI(0, O^.Color), O^.Data, O^.Len);
        OP_RECT : GBoxF(X, Yt, X + O^.W - 1, Yb, O^.Color);
        OP_FRAME : GBoxO(X, Yt, X + O^.W - 1, Yb, O^.Color);
        OP_LINE :
          Begin
            GLn(X, Yt, X + O^.W - 1, Yt, $808080);
            GLn(X, Yt + 1, X + O^.W - 1, Yt + 1, $FFFFFF);
          End;
        OP_BULLET :
          Case O^.Style Of
            0 : GBoxF(X, Yt, X + O^.W - 1, Yb, O^.Color);
            1 : GBoxO(X, Yt, X + O^.W - 1, Yb, O^.Color);
          Else
            Begin
              GBoxF(X, Yt, X + O^.W - 1, Yb, O^.Color);
              GBoxF(X + 2, Yt + 2, X + O^.W - 3, Yb - 2, PageBg);
            End;
          End;
        OP_IMAGE : DrawImageOp(O, X, Yt);
        OP_CTRL : DrawCtl(O^.Data, X, Yt, O^.W, O^.H - 2);
        OP_BGIMG : DrawBgOp(O, X, Yt, Rt, Rb);
      End;
    O := O^.Next;
  End;
  While Clips > 0 Do
  Begin
    Dec(Clips);
    If Clips < 8 Then Dummy := RestoreDC(Ps, -1);
  End;
  { inspecteur : cadre autour de l'element choisi }
  If DevOpen And (DevSel <> Nil) And (DevTab = DT_INSP) Then
  Begin
    Bx0 := 1000000; By0 := 1000000; Bx1 := -1; By1 := -1;
    O := OpFirst;
    While O <> Nil Do
    Begin
      E := O^.Elem; D := 0;
      While (E <> Nil) And (E <> DevSel) And (D < 80) Do
      Begin
        E := E^.Parent; Inc(D);
      End;
      If (E = DevSel) And (O^.W > 0) Then
      Begin
        Bx0 := MinI(Bx0, O^.X); By0 := MinI(By0, O^.Y);
        Bx1 := MaxI(Bx1, O^.X + O^.W); By1 := MaxI(By1, O^.Y + O^.H);
      End;
      O := O^.Next;
    End;
    If Bx1 >= 0 Then
    Begin
      Yt := By0 - ScrollY; Yb := By1 - ScrollY;
      GBoxO(Bx0 - 2, Yt - 2, Bx1 + 1, Yb + 1, $FF8000);
      GBoxO(Bx0 - 1, Yt - 1, Bx1, Yb, $FF8000);
    End;
  End;
  Dummy := EndPaint(H, LongInt(@PaintS));
End;

{ --- defilement --- }

Procedure UpdateScroll;
Var Mx : LongInt;
Begin
  Mx := MaxI(0, PageH - VH);
  If ScrollY > Mx Then ScrollY := Mx;
  If ScrollY < 0 Then ScrollY := 0;
  Dummy := SetScrollRange(VScroll, SB_CTL, 0, (Mx + 15) Div 16, 0);
  Dummy := SetScrollPos(VScroll, SB_CTL, ScrollY Div 16, 1);
  Dummy := EnableWindow(VScroll, Ord(Mx > 0));
End;

Procedure ScrollTo(Y : LongInt);
Begin
  ScrollY := Y;
  UpdateScroll;
  RedrawView;
End;


{ --- mise en page et affichage --- }

{ Redessin partiel : apres chaque mise en page, chaque operation de
  dessin est resumee (position + empreinte du contenu) ; a la suivante,
  seules les operations qui different sont invalidees. Une horloge en JavaScript
  ne fait ainsi redessiner que son texte, sans scintillement de la page. }
Const SIG_MAX = 3000;
Var
  SigX, SigY, SigW, SigH, SigK : Array[0..SIG_MAX - 1] Of LongInt;
  SigN, DX0, DY0, DX1, DY1 : LongInt;

Function SgMix(H, V : LongInt) : LongInt;
Begin
  SgMix := ((H And $FFFFFF) * 33) Xor V;
End;

Function OpSig(O : POp) : LongInt;
Var H, K, I : LongInt; S : String;
Begin
  H := O^.Kind * 31 + O^.Style * 7 + O^.Size;
  H := SgMix(H, O^.Color); H := SgMix(H, O^.Back); H := SgMix(H, O^.Len);
  H := SgMix(H, O^.Link); H := SgMix(H, O^.Data);
  Case O^.Kind Of
    OP_TEXT :
      For K := 0 To MinI(O^.Len, 400) - 1 Do H := SgMix(H, RdB(O^.Data + K));
    OP_IMAGE, OP_BGIMG :
      Begin
        I := O^.Data;
        If (I >= 0) And (I < NImgs) Then
        Begin
          H := SgMix(H, ImState[I]); H := SgMix(H, ImBits[I]);
        End;
      End;
    OP_CTRL :
      Begin
        I := O^.Data;
        If (I >= 0) And (I < NCtls) Then
        Begin
          H := SgMix(H, CtType[I]); H := SgMix(H, Ord(CtChk[I])); H := SgMix(H, CtSel[I]);
          S := CtVal[I];
          For K := 1 To Length(S) Do H := SgMix(H, Ord(S[K]));
        End;
      End;
  End;
  OpSig := H;
End;

Procedure SigTake;
Var O : POp;
Begin
  SigN := 0;
  O := OpFirst;
  While O <> Nil Do
  Begin
    If SigN >= SIG_MAX Then
    Begin
      SigN := -1;
      Exit;
    End;
    SigX[SigN] := O^.X; SigY[SigN] := O^.Y; SigW[SigN] := O^.W; SigH[SigN] := O^.H;
    SigK[SigN] := OpSig(O);
    Inc(SigN);
    O := O^.Next;
  End;
End;

Procedure SigAdd(X, Y, W, H : LongInt);
Begin
  If W <= 0 Then W := 1;
  If H <= 0 Then H := 1;
  DX0 := MinI(DX0, X); DY0 := MinI(DY0, Y); DX1 := MaxI(DX1, X + W); DY1 := MaxI(DY1, Y + H);
End;

Procedure Relayout;
Var Pos, OldPH, OldBg, OldVW, N : LongInt; O : POp; Rc : Array[0..3] Of LongInt;
Begin
  Pos := ScrollY;
  OldPH := PageH; OldBg := PageBg; OldVW := PageW;
  Layout(MaxI(80, VW));
  ScrollY := Pos;
  UpdateScroll;
  NeedLayout := 0;
  LastLayout := KTicks;
  If (SigN < 0) Or (ScrollY <> Pos) Or (PageH <> OldPH) Or (PageBg <> OldBg) Or (PageW <> OldVW) Or
     ViewSource Then
  Begin
    RedrawView;
    SigTake;
    Exit;
  End;
  DX0 := 1000000; DY0 := 1000000; DX1 := -1; DY1 := -1;
  N := 0;
  O := OpFirst;
  While O <> Nil Do
  Begin
    If (N >= SigN) Or (SigX[N] <> O^.X) Or (SigY[N] <> O^.Y) Or (SigW[N] <> O^.W) Or (SigH[N] <> O^.H) Or
       (SigK[N] <> OpSig(O)) Then
    Begin
      SigAdd(O^.X, O^.Y, O^.W, O^.H);
      If N < SigN Then SigAdd(SigX[N], SigY[N], SigW[N], SigH[N]);
    End;
    Inc(N);
    O := O^.Next;
  End;
  While N < SigN Do
  Begin
    SigAdd(SigX[N], SigY[N], SigW[N], SigH[N]);
    Inc(N);
  End;
  SigTake;
  If DX1 < 0 Then Exit;
  { page -> fenetre (origine en haut a gauche), 2 points de marge }
  Rc[0] := MaxI(0, DX0 - 2);
  Rc[1] := MaxI(0, DY0 - ScrollY - 2);
  Rc[2] := MinI(VW, DX1 + 2);
  Rc[3] := MinI(VH, DY1 - ScrollY + 2);
  If (Rc[2] <= Rc[0]) Or (Rc[3] <= Rc[1]) Then Exit;
  Dummy := InvalidateRect(View, LongInt(@Rc), 0);
End;

{ adresse affichee ; si le champ a le focus, elle reste toute
  selectionnee (la frappe suivante la remplace) }
Procedure SetUrlText(U : String);
Begin
  Dummy := SetWindowTextA(UrlEf, Z(U));
  If GetFocus = UrlEf Then Dummy := SendMessageA(UrlEf, EM_SETSEL, 0, -1);
End;

Procedure SetTitle;
Var S : String;
Begin
  If DocTitle <> '' Then S := Copy(DocTitle, 1, 80) + ' - Navigateur Web'
  Else S := 'Navigateur Web de Pasdows 95';
  Dummy := SetWindowTextA(MainWnd, Z(S));
End;

Procedure UpdateButtons;
Begin
  RedrawToolbar;
End;

{ --- chargement des pages --- }

Procedure StartTimer;
Begin
  If TimerOn = 0 Then
  Begin
    Dummy := SetTimer(MainWnd, TIMER_ID, 100, 0);
    TimerOn := 1;
  End;
End;

Procedure ScrollToAnchor(A : String); Forward;
Procedure HistAdd(U : String); Forward;

Procedure Navigate(Url, Post : String; AddHist : Boolean);
Begin
  Url := NormalizeUrl(Url);
  If Url = '' Then Exit;
  If AddHist Then HistMove := 0 Else HistMove := 1;
  { ancre de la page courante : defilement seulement }
  If (Post = '') And (Pos('#', Url) > 0) And (Copy(Url, 1, Pos('#', Url) - 1) = Copy(CurUrl, 1, Pos('#', CurUrl + '#') - 1)) And
     (Root <> Nil) Then
  Begin
    ScrollToAnchor(Copy(Url, Pos('#', Url) + 1, 255));
    CurUrl := Url;
    If AddHist Then HistAdd(Url);
    SetUrlText(Url);
    UpdateButtons;
    Exit;
  End;
  PendUrl := Url; PendPost := Post; Pending := 1;
  If FBusy <> 0 Then FAbort := 1;
  StartTimer;
End;

{ demarrage effectif d'un chargement en attente (fil libre) }
Procedure StartPending;
Begin
  If (Pending = 0) Or (FBusy <> 0) Then Exit;
  Pending := 0;
  LoadingImg := 0;
  LoadUrl := PendUrl;
  ViewSource := False;
  NetN := 0;
  LoadingRes := 0;
  { view-source:adresse : la page est chargee puis montree comme code source }
  SrcMode := StartsWith(LowStr(LoadUrl), 'view-source:');
  If SrcMode Then FetchU := Copy(LoadUrl, 13, 255) Else FetchU := LoadUrl;
  If SplitUrl(FetchU) Then SetStatus('Connexion a ' + UHost + '...')
  Else SetStatus('Ouverture de ' + FetchU + '...');
  SetUrlText(LoadUrl);
  LoadingPage := 1;
  LoadStart := KTicks;
  SetBusy(True);
  FetchT0 := KTicks;
  If Not StartFetch(FetchU, PendPost, 0) Then
  Begin
    LoadingPage := 0;
    Pending := 1;
  End;
  UpdateButtons;
End;

Procedure HistAdd(U : String);
Var K : LongInt;
Begin
  If (HistLen > 0) And (HistUrl[HistPos] = U) Then Exit;
  If HistLen > 0 Then HistLen := HistPos + 1;
  If HistLen >= MAX_HIST Then
  Begin
    For K := 0 To MAX_HIST - 2 Do HistUrl[K] := HistUrl[K + 1];
    HistLen := MAX_HIST - 1;
  End;
  HistUrl[HistLen] := U;
  HistPos := HistLen;
  Inc(HistLen);
End;

Procedure ScrollToAnchor(A : String);
Var K : LongInt;
Begin
  For K := 0 To NAnch - 1 Do
    If AnchName[K] = A Then
    Begin
      ScrollTo(MaxI(0, AnchY[K] - 4));
      Exit;
    End;
End;

Procedure NextImage; Forward;
Procedure SubmitForm(K : LongInt); Forward;
Procedure PageFinish; Forward;
Procedure CheckItem(Id : LongInt; On : Boolean); Forward;
Procedure JsAfterRun; Forward;
Procedure DevRedraw; Forward;
Var DevConSeen : LongInt;
Procedure GoBack; Forward;
Procedure GoForward; Forward;

{ ---------------- JavaScript et ressources de la page ---------------- }

Function ScriptTypeOk(N : PNode) : Boolean;
Var T : String;
Begin
  T := LowStr(GetAttr(N, 'type'));
  ScriptTypeOk := (T = '') Or (Pos('javascript', T) > 0) Or (Pos('ecmascript', T) > 0) Or (T = 'module');
End;

{ CSS <link rel=stylesheet> et <script src> du document, dans l'ordre }
Procedure CollectRes(N : PNode);
Var C : PNode;
Begin
  If N = Nil Then Exit;
  C := N^.First;
  While C <> Nil Do
  Begin
    If C^.Kind = NODE_ELEM Then
    Begin
      If (ResN < 64) And (C^.Tag = TAG_LINK) And (Pos('stylesheet', LowStr(GetAttr(C, 'rel'))) > 0) And
         (GetAttr(C, 'href') <> '') Then
      Begin
        ResNode[ResN] := C; ResKind[ResN] := 1; ResUrl[ResN] := ResolveUrl(BaseUrl, GetAttr(C, 'href'));
        Inc(ResN);
      End
      Else If (ResN < 64) And (C^.Tag = TAG_SCRIPT) And (GetAttr(C, 'src') <> '') And ScriptTypeOk(C) Then
      Begin
        ResNode[ResN] := C; ResKind[ResN] := 2; ResUrl[ResN] := ResolveUrl(BaseUrl, GetAttr(C, 'src'));
        Inc(ResN);
      End
      Else If (ResN < 64) And (C^.Tag = TAG_IFRAME) And (IframeOf(C) = Nil) And
              (StartsWith(LowStr(ResolveUrl(BaseUrl, GetAttr(C, 'src'))), 'http') Or
               StartsWith(LowStr(ResolveUrl(BaseUrl, GetAttr(C, 'src'))), 'file:')) Then
      Begin
        { cadre : sa page, analysee sous l'element }
        ResNode[ResN] := C; ResKind[ResN] := 3; ResUrl[ResN] := ResolveUrl(BaseUrl, GetAttr(C, 'src'));
        Inc(ResN);
      End;
      CollectRes(C);
    End;
    C := C^.Next;
  End;
End;

Procedure NextRes;
Var U : String;
Begin
  While ResNext < ResN Do
  Begin
    U := ResUrl[ResNext];
    If StartsWith(U, 'http:') Or StartsWith(U, 'https:') Or StartsWith(U, 'file:') Then
    Begin
      If ResKind[ResNext] = 1 Then SetStatus('Feuille de style : ' + Copy(U, 1, 80))
      Else If ResKind[ResNext] = 3 Then SetStatus('Cadre : ' + Copy(U, 1, 80))
      Else SetStatus('Script : ' + Copy(U, 1, 80));
      FetchT0 := KTicks;
      If StartFetch(U, '', 1) Then Exit;
    End;
    Inc(ResNext);
  End;
  PageFinish;
End;

{ page d'un cadre (ImgBuf) : gardee dans l'attribut interne #doc et
  analysee ; son arbre devient l'unique enfant de l'element <iframe> }
Procedure IframeLoaded(F : PNode; U : String);
Var A : PAttr; SB, SL, SBg, SFg, SLk : LongInt; SRoot, Sub : PNode; ST, SR, SBase : String; STr : Boolean;
Begin
  JsSetAttr(F, '#doc', ImgBuf, ImgLen);
  A := FindAttr(F, '#doc');
  If (A = Nil) Or (A^.VLen = 0) Then Exit;
  SB := SrcBuf; SL := SrcLen; SRoot := Root; ST := DocTitle; SR := RefreshUrl; SBase := BaseUrl;
  STr := ParseTrunc; SBg := PageBg; SFg := PageFg; SLk := LinkFg;
  SrcBuf := A^.Val; SrcLen := A^.VLen;
  BaseUrl := U;
  ParseDocument;
  Sub := Root;
  If Sub <> Nil Then
  Begin
    ScanDoc(Sub, -1);
    Sub^.Parent := F; Sub^.Next := Nil;
    F^.First := Sub; F^.Last := Sub;
  End;
  SrcBuf := SB; SrcLen := SL; Root := SRoot; DocTitle := ST; RefreshUrl := SR; BaseUrl := SBase;
  ParseTrunc := STr; PageBg := SBg; PageFg := SFg; LinkFg := SLk;
End;

{ ressource recue (ImgBuf) : convertie en page 437 et gardee dans
  l'attribut interne #css ou #js de son element }
Procedure ResLoaded;
Var SB, SL : LongInt;
Begin
  If (ResNext < ResN) And (FStatus < 400) And (ImgLen > 0) Then
  Begin
    SB := SrcBuf; SL := SrcLen;
    SrcBuf := ImgBuf; SrcLen := ImgLen;
    ConvertSource(FCType);
    ImgLen := SrcLen;
    SrcBuf := SB; SrcLen := SL;
    If ResKind[ResNext] = 1 Then JsSetAttr(ResNode[ResNext], '#css', ImgBuf, ImgLen)
    Else If ResKind[ResNext] = 3 Then IframeLoaded(ResNode[ResNext], ResUrl[ResNext])
    Else JsSetAttr(ResNode[ResNext], '#js', ImgBuf, ImgLen);
  End;
  Inc(ResNext);
  NextRes;
End;

{ noeud suivant dans l'ordre du document (sans entrer dans script, style) }
Function NextInDoc(N : PNode) : PNode;
Begin
  If (N^.First <> Nil) And (N^.Kind = NODE_ELEM) And (N^.Tag <> TAG_SCRIPT) And (N^.Tag <> TAG_STYLE) Then
  Begin
    NextInDoc := N^.First;
    Exit;
  End;
  While N <> Nil Do
  Begin
    If N^.Next <> Nil Then
    Begin
      NextInDoc := N^.Next;
      Exit;
    End;
    N := N^.Parent;
  End;
  NextInDoc := Nil;
End;

Procedure SetJsPage;
Begin
  JsPageUrl := CurUrl; JsPageTitle := DocTitle;
  JsViewW := VW; JsViewH := VH;
  JsScreenW := GetSystemMetrics(SM_CXSCREEN); JsScreenH := GetSystemMetrics(SM_CYSCREEN);
End;

{ scripts de la page, dans l'ordre ; le texte de document.write() est
  insere apres son script (et ses propres scripts sont executes) }
Procedure RunPageScripts;
Var N : PNode; A : PAttr; U : TJV; Cnt : LongInt;
Begin
  SetJsPage;
  N := Root; Cnt := 0;
  While (N <> Nil) And (Cnt < 500) Do
  Begin
    If (N^.Kind = NODE_ELEM) And (N^.Tag = TAG_SCRIPT) And ScriptTypeOk(N) And (IframeOf(N) = Nil) Then
    Begin
      Inc(Cnt);
      JvUndef(U);
      A := FindAttr(N, '#js');
      If A <> Nil Then JsRunScript(A^.Val, A^.VLen, 1, U)
      Else If (GetAttr(N, 'src') = '') And (N^.First <> Nil) And (N^.First^.Kind = NODE_TEXT) Then
        JsRunScript(N^.First^.Txt, N^.First^.TLen, 1, U);
      If JsWriteL > 0 Then
      Begin
        JsParseInto(N^.Parent, N^.Next, JsWriteP, JsWriteL);
        JsWriteL := 0;
      End;
    End;
    N := NextInDoc(N);
  End;
  If JsTitleSet Then
  Begin
    DocTitle := JsPageTitle;
    JsTitleSet := False;
  End;
  JsPendingOnload := True;
  JsDirty := False;
End;

{ controles et images apres une modification du DOM : les valeurs deja
  saisies sont gardees }
Procedure RescanDoc;
Var Old, K, J, N, Ni : LongInt;
Begin
  JsRescan := False;
  N := NCtls;
  Old := ArAlloc(N * 16 + 16);
  If Old = 0 Then Exit;
  For K := 0 To N - 1 Do
  Begin
    WrL(Old + K * 16, LongInt(CtNode[K]));
    WrL(Old + K * 16 + 4, Ord(CtChk[K]));
    WrL(Old + K * 16 + 8, CtSel[K]);
    WrL(Old + K * 16 + 12, ArPStr(CtVal[K]));
  End;
  Ni := NImgs;
  NForms := 0; NCtls := 0;
  ScanDoc(Root, -1);
  InitSelects;
  For J := 0 To NCtls - 1 Do
    For K := 0 To N - 1 Do
      If RdL(Old + K * 16) = LongInt(CtNode[J]) Then
      Begin
        CtChk[J] := RdL(Old + K * 16 + 4) <> 0;
        CtSel[J] := RdL(Old + K * 16 + 8);
        If RdL(Old + K * 16 + 12) <> 0 Then CtVal[J] := ArGet(RdL(Old + K * 16 + 12) + 1, RdB(RdL(Old + K * 16 + 12)));
      End;
  { nouvelles images a charger }
  If (NImgs > Ni) And LoadImages And (LoadingImg = 0) And (FBusy = 0) Then
  Begin
    ImgNext := 0;
    NextImage;
  End;
End;

Function JsTimersActive : Boolean;
Var K : LongInt;
Begin
  JsTimersActive := False;
  For K := 0 To JS_MAXTIMERS - 1 Do
    If JsTmUsed[K] Then JsTimersActive := True;
End;

{ code d'une adresse javascript: (%XX decodes) }
Procedure RunJsUrl(U : String);
Var V, D, T : TJV;
Begin
  JvStr(V, Copy(U, 12, 255));
  JsDecodeUri(V, D);
  JvUndef(T);
  SetJsPage;
  JsRunScript(D.P, D.L, 1, T);
  JsAfterRun;
End;

Procedure ClickElem(N : PNode); Forward;

{ apres un script (evenement, minuteur, console) : messages, titre,
  navigation, nouvelle mise en page }
Procedure JsAfterRun;
Var K, P : LongInt; S, A, U : String; N : PNode; Dom : Boolean;
Begin
  If JsTitleSet Then
  Begin
    DocTitle := JsPageTitle;
    JsTitleSet := False;
    SetTitle;
  End;
  K := 0;
  While K < JsAlertN Do
  Begin
    S := JsAlerts[K];
    Inc(K);
    If (Length(S) > 0) And (S[1] = #1) Then
    Begin
      { action differee sur un element : #1action#1adresse }
      Delete(S, 1, 1);
      P := Pos(#1, S);
      A := Copy(S, 1, P - 1);
      N := Pointer(SVal(Copy(S, P + 1, 20), 0));
      If N <> Nil Then
      Begin
        If A = 'click' Then ClickElem(N)
        Else If (A = 'submit') And (N^.Tag = TAG_FORM) Then
        Begin
          P := 0;
          While (P < NCtls) And Not ((CtForm[P] >= 0) And (FmNode[CtForm[P]] = N)) Do Inc(P);
          If P < NCtls Then SubmitForm(P);
        End;
      End;
    End
    Else
      Dummy := MessageBoxA(MainWnd, Z(Copy(S, 1, 250)), Z2('Message de la page Web'), MB_OK Or MB_ICONINFORMATION);
  End;
  JsAlertN := 0;
  If JsRescan Then RescanDoc;
  Dom := JsDirty;
  If JsDirty Then
  Begin
    JsDirty := False;
    LayGen := LayGen + 1;
    Relayout;
  End;
  If JsHistCmd < 0 Then GoBack Else If JsHistCmd > 0 Then GoForward;
  JsHistCmd := 0;
  If JsNavUrl <> '' Then
  Begin
    U := JsNavUrl;
    JsNavUrl := '';
    If StartsWith(LowStr(U), 'javascript:') Then RunJsUrl(U)
    Else Navigate(ResolveUrl(BaseUrl, U), '', True);
  End;
  If JsTimersActive Then StartTimer;
  { outils : redessin seulement si l'onglet affiche a change (sinon une
    horloge en JavaScript redessinerait le panneau chaque seconde) }
  If (JsConGen <> DevConSeen) And (DevTab = DT_CONSOLE) Then DevRedraw
  Else If Dom And ((DevTab = DT_INSP) Or (DevTab = DT_DEBUG)) Then DevRedraw;
  DevConSeen := JsConGen;
End;

{ evenements de chargement : DOMContentLoaded, onload du corps, window.onload }
Procedure PageOnload;
Var B : PNode; Ob : PJObj; V, U, R : TJV;
Begin
  If Not JsReady Or (Root = Nil) Then Exit;
  SetJsPage;
  Dummy := Ord(JsFire(Root, 'domcontentloaded'));
  B := Root;
  Ob := JsNewArr;
  If Ob <> Nil Then
  Begin
    JsCollect(Root, 0, 'body', Ob, True);
    If Ob^.Len > 0 Then
    Begin
      JsArrGet(Ob, 0, V);
      B := Pointer(V.P);
    End;
  End;
  Dummy := Ord(JsFire(B, 'load'));
  { window.onload = function }
  JvStr(U, 'onload');
  If JsFindProp(JsWindow, U.P, U.L) <> Nil Then
  Begin
    V := JsFindProp(JsWindow, U.P, U.L)^.V;
    If (V.K = JV_FUN) Or (V.K = JV_NAT) Then
    Begin
      JsSteps := 0; JsCtl := JC_NONE; JsKill := False; JsDepth := 0;
      JvUndef(U);
      JsCallValue(V, U, 0, R);
      If JsCtl = JC_THROW Then
      Begin
        JsLastErr := 'Exception (onload) : ' + JsToPStr(JsExc);
        JsConsole(JsLastErr, 1);
        Inc(JsErrCount);
      End;
      JsCtl := JC_NONE; JsKill := False;
    End;
  End;
  JsAfterRun;
End;

{ journal reseau : requete terminee }
Procedure NetLogAdd(U : String);
Var K : LongInt; T : String;
Begin
  If NetN >= 100 Then
  Begin
    For K := 0 To 98 Do
    Begin
      NetUrl[K] := NetUrl[K + 1]; NetMeth[K] := NetMeth[K + 1]; NetStat[K] := NetStat[K + 1];
      NetSize[K] := NetSize[K + 1]; NetMs[K] := NetMs[K + 1]; NetType[K] := NetType[K + 1];
    End;
    NetN := 99;
  End;
  K := NetN;
  NetUrl[K] := U;
  If (FTarget = 0) And (PendPost <> '') Then NetMeth[K] := 'POST' Else NetMeth[K] := 'GET';
  NetStat[K] := FStatus;
  If FTarget = 0 Then NetSize[K] := SrcLen Else NetSize[K] := ImgLen;
  NetMs[K] := KTicks - FetchT0;
  T := LowStr(FCType);
  If Pos('html', T) > 0 Then NetType[K] := 'document'
  Else If Pos('css', T) > 0 Then NetType[K] := 'feuille CSS'
  Else If Pos('javascript', T) > 0 Then NetType[K] := 'script'
  Else If StartsWith(T, 'image/') Then NetType[K] := 'image'
  Else If StartsWith(T, 'text/') Then NetType[K] := 'texte'
  Else If T = '' Then NetType[K] := '?'
  Else NetType[K] := Copy(T, 1, 12);
  Inc(NetN);
  If DevTab = DT_NET Then DevRedraw;
End;


{ page recue : conversion, analyse, mise en page, images }
Procedure PageLoaded;
Var CT, S : String; K : LongInt; B : PNode; Cs : PStyle;
Begin
  LoadingPage := 0;
  CT := FCType;
  ArenaReset;
  JsInit;
  HoverElem := Nil;
  DevSel := Nil; DevColN := 0; DevPick := False; DevEditLine := -1; DevSrcSel := 0; DevScrSel := 0;
  For K := 1 To 5 Do If K <> DT_CONSOLE Then DevTop[K] := 0;
  NRules := 0; NForms := 0; NCtls := 0; NImgs := 0; FocusCtl := -1;
  PageBg := $FFFFFF; PageFg := $000000; LinkFg := $0000EE;
  Root := Nil; DocTitle := '';
  CurUrl := FFinalUrl;
  BaseUrl := CurUrl;
  Plain := False; PlainText := False;
  { octets recus, avant conversion en page 437 (Enregistrer sous) }
  RawLen := 0;
  If RawBuf <> 0 Then
  Begin
    MemCopy(SrcBuf, RawBuf, SrcLen);
    RawLen := SrcLen;
  End;
  If SrcMode Then
  Begin
    { code source : rien n'est analyse ; l'adresse garde son prefixe }
    ConvertSource(CT);
    ViewSource := True;
    DocTitle := 'Source de ' + CurUrl;
    CurUrl := 'view-source:' + CurUrl;
  End
  Else If StartsWith(CT, 'image/') Then
  Begin
    { image seule : petite page qui l'affiche }
    FBuf := SrcBuf; FCap := SRC_MAX; FTotal := 0;
    FPutS('<html><head><title>' + CurUrl + '</title></head><body><img src="' + CurUrl + '"></body></html>');
    SrcLen := FTotal;
  End
  Else If StartsWith(CT, 'text/plain') Then
  Begin
    ConvertSource(CT);
    Plain := True; PlainText := True;
  End
  Else ConvertSource(CT);
  If SrcMode Then
  Begin
    PageFinish;
    Exit;
  End;
  If Plain Then
  Begin
    ViewSource := True;
    DocTitle := CurUrl;
    PageFinish;
    Exit;
  End;
  Begin
    Trace('analyse ' + IStr(SrcLen));
    ParseDocument;
    Trace('noeuds');
    ScanDoc(Root, -1);
    InitSelects;
    { feuilles de style et scripts externes : charges d'abord }
    ResN := 0; ResNext := 0;
    CollectRes(Root);
    If ResN > 0 Then
    Begin
      LoadingRes := 1;
      NextRes;
      Exit;
    End;
    PageFinish;
    Exit;
  End;
  PageFinish;
End;

{ page analysee, ressources chargees : scripts, styles, mise en page }
Procedure PageFinish;
Var S : String; K : LongInt; B : PNode; Cs : PStyle;
Begin
  LoadingRes := 0;
  If (Not SrcMode) And (Not Plain) And (Root <> Nil) Then
  Begin
    RunPageScripts;
    Trace('styles');
    NRules := 0;
    MediaW := MaxI(80, VW); MediaDW := GetSystemMetrics(0);
    CollectStyles(Root);
    ScanBg(Root);
    Trace('styles ' + IStr(NRules));
    { fond et couleur du corps par les feuilles de style }
    B := Root^.First;
    While B <> Nil Do
    Begin
      If (B^.Kind = NODE_ELEM) And ((B^.Tag = TAG_HTML) Or (B^.Tag = TAG_BODY)) Then
      Begin
        Cs := NodeStyle(B);
        If Cs <> Nil Then
        Begin
          If Cs^.Back >= 0 Then PageBg := Cs^.Back;
          If Cs^.Color >= 0 Then PageFg := Cs^.Color;
        End;
        If B^.Tag = TAG_HTML Then B := B^.First Else B := Nil;
      End
      Else B := B^.Next;
    End;
  End;
  SetTitle;
  SetUrlText(CurUrl);
  CheckItem(CM_SOURCE, ViewSource);
  If HistMove = 0 Then HistAdd(CurUrl) Else If (HistLen > 0) Then HistUrl[HistPos] := CurUrl;
  ScrollY := 0;
  Trace('mise en page');
  Relayout;
  RedrawView;
  Trace('mise en page faite ' + IStr(PageH));
  K := Pos('#', CurUrl);
  If K > 0 Then ScrollToAnchor(Copy(CurUrl, K + 1, 255));
  S := 'Document : termine';
  If ParseTrunc Or ArFull Then S := 'Document : tronque (page trop grande pour la memoire du navigateur)';
  If (FStatus >= 400) Then S := 'Le serveur a repondu : erreur ' + IStr(FStatus);
  SetStatus(S);
  SetBusy(False);
  { redirection <meta http-equiv="refresh"> }
  If (RefreshUrl <> '') And (RefreshTick < REFRESH_MAX) Then
  Begin
    S := ResolveUrl(BaseUrl, RefreshUrl);
    If S <> CurUrl Then
    Begin
      Inc(RefreshTick);
      Navigate(S, '', False);
      Exit;
    End;
  End;
  RefreshTick := 0;
  { evenements de chargement (scripts de la page) }
  If JsPendingOnload Then
  Begin
    JsPendingOnload := False;
    PageOnload;
  End;
  ImgNext := 0;
  If LoadImages And Not ViewSource Then NextImage;
  UpdateButtons;
End;

Procedure NextImage;
Begin
  LoadingImg := 0;
  While (ImgNext < NImgs) And (ImState[ImgNext] <> 0) Do Inc(ImgNext);
  If (ImgNext >= NImgs) Or (Pending <> 0) Then
  Begin
    If NeedLayout <> 0 Then Relayout;
    Exit;
  End;
  SetStatus('Image ' + IStr(ImgNext + 1) + ' sur ' + IStr(NImgs) + ' : ' + Copy(ImgUrlOf(ImgNext), 1, 80));
  FetchT0 := KTicks;
  If StartFetch(ImgUrlOf(ImgNext), '', 1) Then
  Begin
    LoadingImg := 1;
    StartTimer;
  End;
End;

Procedure ImageLoaded;
Begin
  LoadingImg := 0;
  If (ImgNext < NImgs) Then
  Begin
    If (ImgLen > 0) And DecodeImage(ImgNext) Then
    Begin
      ImState[ImgNext] := 1;
      NeedLayout := 1;
    End
    Else ImState[ImgNext] := 2;
    Inc(ImgNext);
  End;
  { mise en page refaite au plus toutes les 1,5 s pendant le chargement }
  If (NeedLayout <> 0) And (KTicks - LastLayout > 1500) Then Relayout;
  NextImage;
  If (LoadingImg = 0) And (Pending = 0) Then
  Begin
    If NeedLayout <> 0 Then Relayout;
    SetStatus('Document : termine');
    UpdateButtons;
  End;
End;

Procedure TimerTick;
Var S : String;
Begin
  If (FBusy = 0) And (FDone <> 0) Then
  Begin
    FDone := 0;
    If FTarget = 0 Then
    Begin
      NetLogAdd(LoadUrl);
      If Pending = 0 Then PageLoaded Else LoadingPage := 0;
    End
    Else If LoadingRes <> 0 Then
    Begin
      If ResNext < ResN Then NetLogAdd(ResUrl[ResNext]);
      ResLoaded;
    End
    Else
    Begin
      If ImgNext < NImgs Then NetLogAdd(ImgUrlOf(ImgNext));
      ImageLoaded;
    End;
  End;
  { minuteurs des scripts (setTimeout, setInterval) }
  If (FBusy = 0) And (LoadingRes = 0) And JsTimersActive Then
    If JsRunTimers Then JsAfterRun;
  If (Pending <> 0) And (FBusy = 0) Then StartPending;
  If (LoadingPage <> 0) And (FBusy <> 0) Then
  Begin
    S := 'Reception de ' + LoadUrl;
    If FBytes > 0 Then S := 'Reception : ' + IStr(FBytes) + ' octets de ' + Copy(LoadUrl, 1, 60);
    SetStatus(S);
  End;
  If (FBusy = 0) And (Pending = 0) And (LoadingPage = 0) And (LoadingImg = 0) And (LoadingRes = 0) And
     Not JsTimersActive Then
  Begin
    Dummy := KillTimer(MainWnd, TIMER_ID);
    TimerOn := 0;
    If NeedLayout <> 0 Then Relayout;
    UpdateButtons;
  End;
End;

Procedure StopLoading;
Begin
  If FBusy <> 0 Then FAbort := 1;
  Pending := 0;
  ImgNext := NImgs;
  SetStatus('Chargement arrete');
  SetBusy(False);
End;

Procedure GoBack;
Begin
  If HistPos > 0 Then
  Begin
    Dec(HistPos);
    Navigate(HistUrl[HistPos], '', False);
  End;
End;

Procedure GoForward;
Begin
  If HistPos < HistLen - 1 Then
  Begin
    Inc(HistPos);
    Navigate(HistUrl[HistPos], '', False);
  End;
End;

Function HomeUrl : String;
Var S : String;
Begin
  S := PrfStr('BROWSER', 'ACCUEIL');
  If S = '' Then S := 'about:home';
  HomeUrl := S;
End;

{ --- formulaires --- }

Procedure SubmitForm(K : LongInt);
Var F, J, T : LongInt; Q, Nm, Act, Meth, U : String; N : PNode;
Begin
  F := CtForm[K];
  If (F < 0) Or (F >= NForms) Then Exit;
  N := FmNode[F];
  { evenement submit des scripts : return false / preventDefault annule l'envoi }
  If JsHasHandler(N, 'submit') Then
  Begin
    SetJsPage;
    If JsFire(N, 'submit') Then
    Begin
      JsAfterRun;
      Exit;
    End;
    JsAfterRun;
  End;
  Act := GetAttr(N, 'action');
  Meth := LowStr(GetAttr(N, 'method'));
  Q := '';
  For J := 0 To NCtls - 1 Do
    If (CtForm[J] = F) And Not HasAttr(CtNode[J], 'disabled') Then
    Begin
      Nm := GetAttr(CtNode[J], 'name');
      T := CtType[J];
      If (Nm = '') And Not ((T = CT_IMAGE) And (J = K)) Then Continue;
      Case T Of
        CT_TEXT, CT_PASSWORD, CT_HIDDEN, CT_TEXTAREA :
          Q := Q + '&' + FormEncode(Nm) + '=' + FormEncode(CtVal[J]);
        CT_CHECK, CT_RADIO :
          If CtChk[J] Then
          Begin
            If HasAttr(CtNode[J], 'value') Then Q := Q + '&' + FormEncode(Nm) + '=' + FormEncode(CtVal[J])
            Else Q := Q + '&' + FormEncode(Nm) + '=on';
          End;
        CT_SELECT : Q := Q + '&' + FormEncode(Nm) + '=' + FormEncode(OptValue(CtNode[J], CtSel[J]));
        CT_SUBMIT : If J = K Then Q := Q + '&' + FormEncode(Nm) + '=' + FormEncode(CtlLabel(J));
        CT_IMAGE :
          If J = K Then
          Begin
            If Nm <> '' Then Q := Q + '&' + FormEncode(Nm) + '.x=1&' + FormEncode(Nm) + '.y=1'
            Else Q := Q + '&x=1&y=1';
          End;
      End;
    End;
  If (Q <> '') And (Q[1] = '&') Then Delete(Q, 1, 1);
  U := ResolveUrl(BaseUrl, Act);
  If Act = '' Then U := CurUrl;
  If Meth = 'post' Then Navigate(U, Q, True)
  Else
  Begin
    J := Pos('?', U);
    If J > 0 Then U := Copy(U, 1, J - 1);
    J := Pos('#', U);
    If J > 0 Then U := Copy(U, 1, J - 1);
    Navigate(U + '?' + Q, '', True);
  End;
End;

Procedure ResetForm(K : LongInt);
Var J : LongInt;
Begin
  For J := 0 To NCtls - 1 Do
    If CtForm[J] = CtForm[K] Then
    Begin
      CtChk[J] := HasAttr(CtNode[J], 'checked');
      If CtType[J] = CT_TEXTAREA Then CtVal[J] := NodeText(CtNode[J])
      Else If CtType[J] In [CT_TEXT, CT_PASSWORD] Then CtVal[J] := GetAttr(CtNode[J], 'value');
    End;
  InitSelects;
  RedrawView;
End;

Procedure CtlClick(K : LongInt; Shift : Boolean);
Var J, N : LongInt; Nm : String;
Begin
  Case CtType[K] Of
    CT_TEXT, CT_PASSWORD, CT_TEXTAREA : FocusCtl := K;
    CT_CHECK :
      Begin
        CtChk[K] := Not CtChk[K];
        FocusCtl := K;
      End;
    CT_RADIO :
      Begin
        Nm := GetAttr(CtNode[K], 'name');
        For J := 0 To NCtls - 1 Do
          If (CtType[J] = CT_RADIO) And (CtForm[J] = CtForm[K]) And (GetAttr(CtNode[J], 'name') = Nm) Then
            CtChk[J] := False;
        CtChk[K] := True;
        FocusCtl := K;
      End;
    CT_SELECT :
      Begin
        N := OptCount(CtNode[K]);
        If N > 0 Then
        Begin
          If Shift Then CtSel[K] := (CtSel[K] + N - 1) Mod N Else CtSel[K] := (CtSel[K] + 1) Mod N;
        End;
        FocusCtl := K;
        SetStatus('Liste : ' + OptText(CtNode[K], CtSel[K]) + '   (clic : suivant, Maj+clic : precedent)');
        If JsFire(CtNode[K], 'change') Then ;
        JsAfterRun;
      End;
    CT_SUBMIT, CT_IMAGE : SubmitForm(K);
    CT_RESET : ResetForm(K);
    CT_BUTTON : SetStatus('Ce bouton demande JavaScript, qui n''est pas pris en charge.');
  End;
  RedrawView;
End;

{ touche (WM_KEYDOWN) pour le champ de formulaire qui a le focus ; vrai
  si traitee }
Function CtlVKey(Vk : LongInt) : Boolean;
Var K, N : LongInt; R : Boolean;
Begin
  R := False;
  CtlVKey := False;
  K := FocusCtl;
  If (K < 0) Or (K >= NCtls) Then Exit;
  If CtType[K] In [CT_TEXT, CT_PASSWORD, CT_TEXTAREA] Then
  Begin
    If Vk = VK_RETURN Then
    Begin
      If CtType[K] = CT_TEXTAREA Then CtVal[K] := CtVal[K] + ' ' Else SubmitForm(K);
      R := True;
    End
    Else If Vk = VK_BACK Then
    Begin
      If Length(CtVal[K]) > 0 Then Delete(CtVal[K], Length(CtVal[K]), 1);
      R := True;
    End
    Else If Vk = VK_ESCAPE Then
    Begin
      FocusCtl := -1;
      R := True;
    End
    { la barre d'espacement ecrit dans le champ (WM_CHAR) au lieu de
      faire defiler la page }
    Else If Vk = VK_SPACE Then
    Begin
      CtlVKey := True;
      Exit;
    End;
  End
  Else If CtType[K] = CT_SELECT Then
  Begin
    N := OptCount(CtNode[K]);
    If (Vk = VK_DOWN) And (CtSel[K] < N - 1) Then
    Begin
      Inc(CtSel[K]);
      R := True;
    End
    Else If (Vk = VK_UP) And (CtSel[K] > 0) Then
    Begin
      Dec(CtSel[K]);
      R := True;
    End;
  End
  Else If (CtType[K] In [CT_CHECK, CT_RADIO]) And (Vk = VK_SPACE) Then
  Begin
    CtlClick(K, False);
    R := True;
  End;
  If R Then RedrawView;
  CtlVKey := R;
End;

{ caractere (WM_CHAR) dans un champ de saisie ; vrai si traite }
Function CtlChar(Ch : LongInt) : Boolean;
Var K : LongInt;
Begin
  CtlChar := False;
  K := FocusCtl;
  If (K < 0) Or (K >= NCtls) Then Exit;
  If Not (CtType[K] In [CT_TEXT, CT_PASSWORD, CT_TEXTAREA]) Then Exit;
  If (Ch < 32) Or (Ch > 255) Then Exit;
  If Length(CtVal[K]) < 200 Then CtVal[K] := CtVal[K] + Chr(Ch);
  RedrawView;
  CtlChar := True;
End;

{ --- souris dans la page --- }

Function HitOp(X, Y : LongInt) : POp;
Var O, R : POp; Py : LongInt;
Begin
  R := Nil;
  Py := Y + ScrollY;
  O := OpFirst;
  While O <> Nil Do
  Begin
    If (X >= O^.X) And (X < O^.X + O^.W) And (Py >= O^.Y) And (Py < O^.Y + O^.H) Then
      If (O^.Kind = OP_TEXT) Or (O^.Kind = OP_IMAGE) Or (O^.Kind = OP_CTRL) Then R := O;
    O := O^.Next;
  End;
  HitOp := R;
End;

{ action par defaut d'un clic : controle, ou lien (U) }
Procedure DefaultClick(Ctl : LongInt; U : String; Shift : Boolean);
Begin
  If Ctl >= 0 Then
  Begin
    CtlClick(Ctl, Shift);
    Exit;
  End;
  If FocusCtl >= 0 Then
  Begin
    FocusCtl := -1;
    RedrawView;
  End;
  If U <> '' Then
  Begin
    If StartsWith(LowStr(U), 'javascript:') Then RunJsUrl(U)
    Else If StartsWith(U, 'mailto:') Then ShowMsg('Adresse de courrier : ' + Copy(U, 8, 200), 'Courrier', MB_OK Or MB_INFORMATION)
    Else Navigate(U, '', True);
  End;
End;

Procedure DevPicked(N : PNode); Forward;

Procedure ViewClick(X, Y : LongInt; Shift : Boolean);
Var O : POp; U : String; Ctl : LongInt; Tgt : PNode;
Begin
  O := HitOp(X, Y);
  Ctl := -1; U := ''; Tgt := Nil;
  If O <> Nil Then
  Begin
    Tgt := O^.Elem;
    If O^.Kind = OP_CTRL Then Ctl := O^.Data;
    If O^.Link <> 0 Then U := LinkUrl(O^.Link);
  End;
  { outils de developpement : selection d'un element de la page }
  If DevPick Then
  Begin
    DevPicked(Tgt);
    Exit;
  End;
  { evenement click des scripts ; preventDefault / return false annule }
  If Tgt <> Nil Then
  Begin
    SetJsPage;
    If JsFire(Tgt, 'click') Then
    Begin
      JsAfterRun;
      Exit;
    End;
    JsAfterRun;
  End;
  DefaultClick(Ctl, U, Shift);
End;

{ element.click() d'un script }
Procedure ClickElem(N : PNode);
Var K : LongInt;
Begin
  If N = Nil Then Exit;
  If JsFire(N, 'click') Then Exit;
  K := N^.Aux - 1;
  If (K >= 0) And (K < NCtls) And (CtNode[K] = N) Then DefaultClick(K, '', False)
  Else If (N^.Tag = TAG_A) And HasAttr(N, 'href') Then DefaultClick(-1, ResolveUrl(BaseUrl, GetAttr(N, 'href')), False);
End;

Procedure ViewHover(X, Y : LongInt);
Var O : POp; S : String; E : PNode; Fired : Boolean;
Begin
  O := HitOp(X, Y);
  S := '';
  If (O <> Nil) And (O^.Link <> 0) Then S := LinkUrl(O^.Link);
  { mouseover / mouseout des scripts }
  If O <> Nil Then E := O^.Elem Else E := Nil;
  If E <> HoverElem Then
  Begin
    Fired := False;
    If (HoverElem <> Nil) And JsHasHandler(HoverElem, 'mouseout') Then
    Begin
      Dummy := Ord(JsFire(HoverElem, 'mouseout'));
      Fired := True;
    End;
    HoverElem := E;
    If (E <> Nil) And JsHasHandler(E, 'mouseover') Then
    Begin
      Dummy := Ord(JsFire(E, 'mouseover'));
      Fired := True;
    End;
    If Fired Then JsAfterRun;
  End;
  If S <> LinkHover Then
  Begin
    LinkHover := S;
    If S <> '' Then SetStatus(S)
    Else If (LoadingPage = 0) And (LoadingImg = 0) Then SetStatus('Document : termine');
  End;
End;

Function MainKey(Vk : LongInt) : Boolean; Forward;
Function MainSysKey(Vk : LongInt) : Boolean; Forward;

{ curseur dans la page : sablier pendant le chargement }
Procedure ViewCursor;
Begin
  If Busy Then Dummy := SetCursor(CurWait) Else Dummy := SetCursor(CurArrow);
End;

Procedure ShowContext(X, Y : LongInt); Forward;

Function ViewProc(H, Msg, WP, LP : LongInt) : LongInt; stdcall;
Begin
  ViewProc := 0;
  Case Msg Of
    WM_PAINT : PaintView(H);
    WM_ERASEBKGND : ViewProc := 1;
    WM_RBUTTONDOWN :
      Begin
        B2Down := True;
        Dummy := SetFocus(H);
      End;
    WM_RBUTTONUP :
      { seulement apres un bouton droit enfonce dans la page : un clic
        synthetise en retard (menu du bureau qui a lance le navigateur)
        n'ouvre pas le menu contextuel }
      If B2Down Then
      Begin
        B2Down := False;
        ShowContext(S16(LP), S16(LP Shr 16));
      End;
    WM_LBUTTONDOWN :
      Begin
        Dummy := SetFocus(H);
        ViewClick(S16(LP), S16(LP Shr 16), (WP And 4) <> 0);
      End;
    WM_MOUSEMOVE :
      Begin
        ViewHover(S16(LP), S16(LP Shr 16));
        ViewCursor;
      End;
    WM_MOUSEWHEEL : ScrollTo(ScrollY - (S16(WP Shr 16) * 48) Div 120);
    WM_KEYDOWN :
      Begin
        If CtlVKey(WP) Then Exit;
        Case WP Of
          VK_UP : ScrollTo(ScrollY - 16);
          VK_DOWN : ScrollTo(ScrollY + 16);
          VK_PRIOR : ScrollTo(ScrollY - VH + 24);
          VK_NEXT, VK_SPACE : ScrollTo(ScrollY + VH - 24);
          VK_HOME : ScrollTo(0);
          VK_END : ScrollTo(PageH);
          VK_BACK : GoBack;
        Else
          If Not MainKey(WP) Then ViewProc := DefWindowProcA(H, Msg, WP, LP);
        End;
      End;
    WM_SYSKEYDOWN :
      If Not MainSysKey(WP) Then ViewProc := DefWindowProcA(H, Msg, WP, LP);
    WM_CHAR : Dummy := Ord(CtlChar(WP And 255));
  Else
    ViewProc := DefWindowProcA(H, Msg, WP, LP);
  End;
End;

{ --- barre d'outils --- }

Function BtnX(K : LongInt) : LongInt;
Begin
  If K >= BT_MARK Then BtnX := 6 + K * 38 + 10 Else BtnX := 6 + K * 38;
End;

Function BtnEnabled(K : LongInt) : Boolean;
Begin
  Case K Of
    BT_BACK : BtnEnabled := HistPos > 0;
    BT_FWD : BtnEnabled := HistPos < HistLen - 1;
    BT_STOP : BtnEnabled := (FBusy <> 0) Or (Pending <> 0) Or (LoadingPage <> 0) Or (LoadingImg <> 0);
    BT_SRC : BtnEnabled := CurUrl <> '';
  Else
    BtnEnabled := True;
  End;
End;

Function BtnHint(K : LongInt) : String;
Begin
  Case K Of
    BT_BACK : BtnHint := 'Pr' + Chr(130) + 'c' + Chr(130) + 'dent : page pr' + Chr(130) + 'c' + Chr(130) +
                         'dente (Alt+Fl' + Chr(138) + 'che gauche)';
    BT_FWD : BtnHint := 'Suivant : page suivante (Alt+Fl' + Chr(138) + 'che droite)';
    BT_STOP : BtnHint := 'Arr' + Chr(136) + 'ter le chargement (' + Chr(144) + 'chap)';
    BT_RELOAD : BtnHint := 'Actualiser la page (F5)';
    BT_HOME : BtnHint := 'Page d''accueil';
    BT_MARK : BtnHint := 'Favori : ajouter cette page aux signets';
  Else
    BtnHint := 'Source de la page (Ctrl+U)';
  End;
End;

Procedure PaintClient(H : LongInt);
Var K, X, Y, A, D, Ct : LongInt; Dn : Boolean;
Begin
  D := BeginPaint(H, LongInt(@PaintS));
  If D = 0 Then Exit;
  DrawBegin(D);
  Ct := TBH + ADH;
  { fonds : barre d'outils, ligne de l'adresse, bords, barre d'etat (la
    page, les outils et la barre de defilement se peignent eux-memes) }
  GBoxF(0, 0, CW - 1, Ct - 1, FACE);
  GBoxF(0, CH - SBH, CW - 1, CH - 1, FACE);
  GBoxF(0, Ct, 1, CH - SBH - 1, FACE);
  GBoxF(2 + VW + SCW, Ct, CW - 1, CH - SBH - 1, FACE);
  GBoxF(0, Ct + VH + DevH, CW - 1, CH - SBH - 1, FACE);
  { barre d'outils }
  Bevel(0, 0, CW - 1, TBH - 1, True);
  Y := 4;
  For K := 0 To NBTN - 1 Do
  Begin
    X := BtnX(K);
    Dn := (BtnDown = K) And (BtnHover = K);
    Btn95(X, Y, X + 35, Y + 33, Dn);
    If Dn Then A := 1 Else A := 0;
    DrawIconAt(X + 2 + A, Y + 1 + A, K, Not BtnEnabled(K));
  End;
  { separateur }
  GLn(BtnX(BT_MARK) - 7, Y, BtnX(BT_MARK) - 7, Y + 33, $808080);
  GLn(BtnX(BT_MARK) - 6, Y, BtnX(BT_MARK) - 6, Y + 33, $FFFFFF);
  { globe : chargement en cours }
  X := CW - 44;
  If X > BtnX(NBTN - 1) + 44 Then
  Begin
    GBoxF(X, Y, X + 35, Y + 33, $000000);
    Bevel(X - 1, Y - 1, X + 36, Y + 34, False);
    DrawIconAt(X + 2, Y + 1, NBTN, Not ((FBusy <> 0) Or (LoadingPage <> 0) Or (LoadingImg <> 0)));
  End;
  { ligne de l'adresse }
  TextS(6, TBH + 7, 'Adresse :', $000000);
  { barre d'etat }
  Bevel(2, CH - SBH + 2, CW - 3, CH - 3, False);
  TextS(8, CH - SBH + 3, Copy(StatusText, 1, MaxI(0, (CW - 20) Div 8)), $000000);
  Dummy := EndPaint(H, LongInt(@PaintS));
  { le fond de la ligne de l'adresse passe sous le champ et le bouton }
  If PaintS.T < TBH + ADH Then
  Begin
    Dummy := InvalidateRect(UrlEf, 0, 1);
    Dummy := InvalidateRect(GoBtn, 0, 1);
  End;
End;

Function BtnAt(X, Y : LongInt) : LongInt;
Var K : LongInt;
Begin
  BtnAt := -1;
  If (Y < 4) Or (Y > 4 + 33) Then Exit;
  For K := 0 To NBTN - 1 Do
    If (X >= BtnX(K)) And (X <= BtnX(K) + 35) Then BtnAt := K;
End;

{ ==================================================================== }
{ Boites de dialogue : saisie d'un texte, liste (signets, historique)   }
{ ==================================================================== }

Const
  DM_URL = 1; DM_PROXY = 2; DM_FILE = 3; DM_SAVE = 4; DM_MARKS = 11; DM_HIST = 12;

Procedure CloseDlg;
Var W : LongInt;
Begin
  W := DlgWnd;
  DlgWnd := 0; DlgEf := 0; DlgLb := 0;
  If W <> 0 Then
  Begin
    Dummy := DestroyWindow(W);
    Dummy := SetFocus(View);
  End;
End;

{ nom de fichier propose : dernier segment de l'adresse (sans ? ni #),
  index.html s'il est vide, .html s'il n'a pas d'extension ; caracteres
  interdits remplaces par _ }
Function DefaultSaveName : String;
Var U, N : String; K : LongInt;
Begin
  U := CurUrl;
  If StartsWith(U, 'view-source:') Then U := Copy(U, 13, 255);
  If Pos('?', U) > 0 Then U := Copy(U, 1, Pos('?', U) - 1);
  If Pos('#', U) > 0 Then U := Copy(U, 1, Pos('#', U) - 1);
  If Pos('://', U) > 0 Then U := Copy(U, Pos('://', U) + 3, 255);
  N := '';
  K := Length(U);
  While (K >= 1) And (U[K] <> '/') And (U[K] <> '\') Do Dec(K);
  If K >= 1 Then N := Copy(U, K + 1, 255);
  If N = '' Then N := 'index.html';
  If Pos('.', N) = 0 Then N := N + '.html';
  For K := 1 To Length(N) Do
    If N[K] In [':', '*', '?', '"', '<', '>', '|', '%'] Then N[K] := '_';
  DefaultSaveName := 'C:\' + Copy(N, 1, 60);
End;

Function FileThere(F : String) : Boolean;
Var B : Array[0..299] Of Byte; H : LongInt;
Begin
  PutZ(LongInt(@B), F);
  { ouvrir seulement s'il existe (lecture) }
  H := CreateFileA(LongInt(@B), GENERIC_READ, 1, 0, OPEN_EXISTING, 0, 0);
  If (H <> INVALID_HANDLE) And (H <> 0) Then
  Begin
    Dummy := CloseHandle(H);
    FileThere := True;
  End
  Else FileThere := False;
End;

{ fenetre de dialogue (classe PasdowsBrowserDlg) centree sur l'ecran }
Function DlgCreate(Title : String; W, H : LongInt) : LongInt;
Var Sw, Sh : LongInt;
Begin
  CloseDlg;
  Sw := GetSystemMetrics(SM_CXSCREEN); Sh := GetSystemMetrics(SM_CYSCREEN);
  PutZ(LongInt(@NameZ3), 'PasdowsBrowserDlg');
  DlgWnd := CreateWindowExA(WS_EX_DLGMODALFRAME, LongInt(@NameZ3), Z(Title),
                            WS_POPUP Or WS_CAPTION Or WS_SYSMENU,
                            MaxI(0, (Sw - W) Div 2), MaxI(0, (Sh - H) Div 2), W, H, 0, 0, Inst, 0);
  DlgCreate := DlgWnd;
End;

Function DlgCtl(Cls, Txt : String; Style, X, Y, W, H, Id : LongInt) : LongInt;
Begin
  PutZ(LongInt(@NameZ3), Cls);
  DlgCtl := CreateWindowExA(0, LongInt(@NameZ3), Z(Txt), WS_CHILD Or WS_VISIBLE Or WS_TABSTOP Or Style,
                            X, Y, W, H, DlgWnd, Id, Inst, 0);
End;

Procedure OpenInput(Mode : LongInt; Title, Prompt, Def : String);
Begin
  DlgMode := Mode; DlgPrompt := Prompt;
  If DlgCreate(Title, 520, 140) = 0 Then Exit;
  DlgLb := 0;
  DlgEf := DlgCtl('EDIT', Def, WS_BORDER Or ES_AUTOHSCROLL, 8, 46, 496, 22, ID_DEF);
  Dummy := SendMessageA(DlgEf, EM_LIMITTEXT, 250, 0);
  Dummy := DlgCtl('BUTTON', 'OK', BS_DEFPUSHBUTTON, 324, 78, 86, 26, ID_DOK);
  Dummy := DlgCtl('BUTTON', 'Annuler', BS_PUSHBUTTON, 418, 78, 86, 26, ID_DCANCEL);
  Dummy := ShowWindow(DlgWnd, 1);
  Dummy := UpdateWindow(DlgWnd);
  Dummy := SetFocus(DlgEf);
  Dummy := SendMessageA(DlgEf, EM_SETSEL, 0, -1);
End;

{ signets : BROWSER.INI, section SIGNETS, cles 1..64 "adresse|titre" }
Function MarkGet(K : LongInt) : String;
Begin
  MarkGet := PrfStr('SIGNETS', IStr(K));
End;

Function MarkCount : LongInt;
Var K : LongInt;
Begin
  K := 0;
  While (K < MAX_MARKS) And (MarkGet(K + 1) <> '') Do Inc(K);
  MarkCount := K;
End;

Procedure AddMark;
Var N : LongInt; T : String;
Begin
  If CurUrl = '' Then Exit;
  N := MarkCount;
  If N >= MAX_MARKS Then
  Begin
    ShowMsg('La liste des signets est pleine (64).', 'Signets', MB_OK Or MB_WARNING);
    Exit;
  End;
  T := DocTitle;
  If T = '' Then T := CurUrl;
  PrfPut('SIGNETS', IStr(N + 1), Copy(CurUrl + '|' + Copy(T, 1, 60), 1, 250));
  SetStatus('Signet ajout' + Chr(130) + ' : ' + T);
End;

Procedure DelMark(I : LongInt);
Var N, K : LongInt;
Begin
  N := MarkCount;
  For K := I To N - 1 Do PrfPut('SIGNETS', IStr(K), MarkGet(K + 1));
  PrfPut('SIGNETS', IStr(N), '');
End;

Procedure FillList;
Var K, N : LongInt; S : String;
Begin
  Dummy := SendMessageA(DlgLb, LB_RESETCONTENT, 0, 0);
  If DlgMode = DM_MARKS Then
  Begin
    N := MarkCount;
    For K := 1 To N Do
    Begin
      S := MarkGet(K);
      If Pos('|', S) > 0 Then S := Copy(S, Pos('|', S) + 1, 80) + '  (' + Copy(S, 1, Pos('|', S) - 1) + ')';
      Dummy := SendMessageA(DlgLb, LB_ADDSTRING, 0, Z(Copy(S, 1, 200)));
    End;
  End
  Else
    For K := HistLen - 1 DownTo 0 Do Dummy := SendMessageA(DlgLb, LB_ADDSTRING, 0, Z(HistUrl[K]));
  Dummy := SendMessageA(DlgLb, LB_SETCURSEL, 0, 0);
End;

Procedure OpenList(Mode : LongInt; Title : String);
Begin
  DlgMode := Mode;
  If DlgCreate(Title, 500, 330) = 0 Then Exit;
  DlgEf := 0;
  DlgLb := DlgCtl('LISTBOX', '', WS_BORDER Or LBS_NOTIFY, 8, 8, 476, 244, ID_DLIST);
  Dummy := DlgCtl('BUTTON', 'Ouvrir', BS_DEFPUSHBUTTON, 8, 262, 94, 26, ID_DOK);
  If DlgMode = DM_MARKS Then
    Dummy := DlgCtl('BUTTON', 'Supprimer', BS_PUSHBUTTON, 110, 262, 94, 26, ID_DDEL);
  Dummy := DlgCtl('BUTTON', 'Fermer', BS_PUSHBUTTON, 390, 262, 94, 26, ID_DCANCEL);
  FillList;
  Dummy := ShowWindow(DlgWnd, 1);
  Dummy := UpdateWindow(DlgWnd);
  Dummy := SetFocus(DlgLb);
End;

Procedure SavePage(F : String);
Var B : Array[0..299] Of Byte; H, W : LongInt;
Begin
  PutZ(LongInt(@B), F);
  H := CreateFileA(LongInt(@B), GENERIC_WRITE, 0, 0, CREATE_ALWAYS, $80, 0);
  If (H = INVALID_HANDLE) Or (H = 0) Then
  Begin
    ShowMsg('Impossible de cr' + Chr(130) + 'er le fichier ' + F + '.', 'Enregistrer', MB_OK Or MB_ERROR);
    Exit;
  End;
  W := 0;
  If RawLen > 0 Then Dummy := WriteFile(H, RawBuf, RawLen, LongInt(@W), 0)
  Else Dummy := WriteFile(H, SrcBuf, SrcLen, LongInt(@W), 0);
  Dummy := CloseHandle(H);
  SetStatus('Page enregistr' + Chr(130) + 'e : ' + F + ' (' + IStr(W) + ' octets)');
End;

{ Enregistrer sous : confirmation si le fichier existe deja }
Procedure SaveAs(S : String);
Begin
  If S = '' Then Exit;
  If FileThere(S) Then
  Begin
    If MessageBoxA(MainWnd, Z('Le fichier existe d' + Chr(130) + 'j' + Chr(133) + ' : ' + S + '. Le remplacer ?'),
                   Z2('Confirmer le remplacement'), MB_YESNO Or MB_QUERY) = IDYES Then
      SavePage(S);
  End
  Else SavePage(S);
End;

{ boites communes Ouvrir et Enregistrer sous de Windows 95 (COMDLG32) ;
  faux si annulee }
Function GetOpenFileNameA(P : LongInt) : LongInt; stdcall;
  external 'comdlg32.dll' name 'GetOpenFileNameA';
Function GetSaveFileNameA(P : LongInt) : LongInt; stdcall;
  external 'comdlg32.dll' name 'GetSaveFileNameA';

Function FileDialog(Save : Boolean; Title : String; Var F : String) : Boolean;
Var Ofn : Array[0..21] Of LongInt; Fb : Array[0..299] Of Byte;
    Flt : Array[0..199] Of Byte; Tb : Array[0..99] Of Byte; S : String; K : LongInt;
Begin
  FileDialog := False;
  For K := 0 To 21 Do Ofn[K] := 0;
  { filtre : paires "description", "motif" terminees par un zero double }
  S := 'Pages Web (*.htm;*.html)' + #0 + '*.htm;*.html' + #0 + 'Tous les fichiers (*.*)' + #0 + '*.*' + #0 + #0;
  For K := 1 To Length(S) Do Flt[K - 1] := Ord(S[K]);
  PutZ(LongInt(@Fb), F);
  PutZ(LongInt(@Tb), Title);
  Ofn[0] := 76; Ofn[1] := MainWnd; Ofn[2] := Inst;
  Ofn[3] := LongInt(@Flt); Ofn[6] := 1;
  Ofn[7] := LongInt(@Fb); Ofn[8] := 290;
  Ofn[12] := LongInt(@Tb);
  If Save Then
  Begin
    Ofn[13] := $0002 Or $0004;       { OFN_OVERWRITEPROMPT, OFN_HIDEREADONLY }
    If GetSaveFileNameA(LongInt(@Ofn)) = 0 Then Exit;
  End
  Else
  Begin
    Ofn[13] := $1000 Or $0004;       { OFN_FILEMUSTEXIST, OFN_HIDEREADONLY }
    If GetOpenFileNameA(LongInt(@Ofn)) = 0 Then Exit;
  End;
  F := GetZ(LongInt(@Fb));
  FileDialog := F <> '';
End;

Procedure DlgDone;
Var S : String; I : LongInt;
Begin
  If DlgEf <> 0 Then
  Begin
    Dummy := GetWindowTextA(DlgEf, LongInt(@TxtBuf), 250);
    S := TrimS(GetZ(LongInt(@TxtBuf)));
  End
  Else S := '';
  I := -1;
  If DlgLb <> 0 Then I := SendMessageA(DlgLb, LB_GETCURSEL, 0, 0);
  CloseDlg;
  Case DlgMode Of
    DM_URL : If S <> '' Then Navigate(S, '', True);
    DM_FILE :
      If S <> '' Then
      Begin
        While Pos('\', S) > 0 Do S[Pos('\', S)] := '/';
        Navigate('file:///' + S, '', True);
      End;
    DM_PROXY :
      Begin
        PrfPut('BROWSER', 'PROXY', S);
        ProxyLoad;
        If ProxyHost <> '' Then SetStatus('Proxy : ' + ProxyHost + ':' + IStr(ProxyPort))
        Else SetStatus('Connexion directe (sans proxy)');
      End;
    DM_SAVE : SaveAs(S);
    DM_MARKS :
      If (I >= 0) And (I < MarkCount) Then
      Begin
        S := MarkGet(I + 1);
        If Pos('|', S) > 0 Then S := Copy(S, 1, Pos('|', S) - 1);
        Navigate(S, '', True);
      End;
    DM_HIST :
      If (I >= 0) And (I < HistLen) Then Navigate(HistUrl[HistLen - 1 - I], '', True);
  End;
End;

{ consigne de la boite de saisie, sur deux lignes au besoin }
Procedure DlgPaintPrompt;
Var S, T : String; M, K : LongInt;
Begin
  S := DlgPrompt; T := '';
  M := 62;
  If Length(S) > M Then
  Begin
    K := M;
    While (K > 1) And (S[K] <> ' ') Do Dec(K);
    If K <= 1 Then K := M;
    T := Copy(S, K + 1, 255);
    S := Copy(S, 1, K);
  End;
  TextS(8, 6, S, 0);
  TextS(8, 24, T, 0);
End;

Function DlgProc(H, Msg, WP, LP : LongInt) : LongInt; stdcall;
Var D, I : LongInt;
Begin
  DlgProc := 0;
  Case Msg Of
    WM_PAINT :
      Begin
        D := BeginPaint(H, LongInt(@PaintS));
        If D <> 0 Then
        Begin
          DrawBegin(D);
          GBoxF(0, 0, 799, 599, FACE);
          If (H = DlgWnd) And (DlgEf <> 0) Then DlgPaintPrompt;
          Dummy := EndPaint(H, LongInt(@PaintS));
        End;
      End;
    WM_ERASEBKGND : DlgProc := 1;
    WM_COMMAND :
      If H = DlgWnd Then
        Case WP And $FFFF Of
          ID_DOK : DlgDone;
          ID_DCANCEL : CloseDlg;
          ID_DDEL :
            Begin
              I := SendMessageA(DlgLb, LB_GETCURSEL, 0, 0);
              If I >= 0 Then
              Begin
                DelMark(I + 1);
                FillList;
              End;
            End;
          ID_DLIST : If (WP Shr 16) = LBN_DBLCLK Then DlgDone;
        End;
    WM_KEYDOWN :
      If WP = VK_ESCAPE Then CloseDlg
      Else If WP = VK_RETURN Then DlgDone;
    WM_CLOSE : If H = DlgWnd Then CloseDlg Else Dummy := DestroyWindow(H);
  Else
    DlgProc := DefWindowProcA(H, Msg, WP, LP);
  End;
End;

{ ==================================================================== }
{ Code QR de la page (menu contextuel)                                  }
{ ==================================================================== }

{ adresse pour le code QR : caracteres non ASCII en UTF-8 (%XX) }
Function QrUrl(U : String) : String;
Var K, C : LongInt; R : String;
Begin
  R := '';
  For K := 1 To Length(U) Do
  Begin
    C := Ord(U[K]);
    If C < 128 Then R := R + U[K]
    Else
    Begin
      C := CpToUni(C);
      If C < $800 Then
        R := R + '%' + HexCh((($C0 Or (C Shr 6)) Shr 4) And 15) + HexCh(($C0 Or (C Shr 6)) And 15) +
             '%' + HexCh((($80 Or (C And 63)) Shr 4) And 15) + HexCh(($80 Or (C And 63)) And 15)
      Else
        R := R + '%' + HexCh((($E0 Or (C Shr 12)) Shr 4) And 15) + HexCh(($E0 Or (C Shr 12)) And 15) +
             '%' + HexCh((($80 Or ((C Shr 6) And 63)) Shr 4) And 15) + HexCh(($80 Or ((C Shr 6) And 63)) And 15) +
             '%' + HexCh((($80 Or (C And 63)) Shr 4) And 15) + HexCh(($80 Or (C And 63)) And 15);
    End;
  End;
  QrUrl := R;
End;

Function QrScale : LongInt;
Begin
  QrScale := MaxI(2, MinI(6, 300 Div (QrSize + 8)));
End;

Function QrProc(H, Msg, WP, LP : LongInt) : LongInt; stdcall;
Var D, Sc, X0, Y0, X, Y, Fl, K, C : LongInt; Rc : Array[0..3] Of LongInt; S : String;
Begin
  QrProc := 0;
  Case Msg Of
    WM_PAINT :
      Begin
        D := BeginPaint(H, LongInt(@PaintS));
        If D = 0 Then Exit;
        DrawBegin(D);
        Dummy := GetClientRect(H, LongInt(@Rc));
        Sc := QrScale;
        X0 := (Rc[2] - QrSize * Sc) Div 2;
        Y0 := 4 * Sc;
        { fond blanc autour du code seulement : pas de scintillement }
        GBoxF(0, 0, Rc[2] - 1, Y0 - 1, $FFFFFF);
        GBoxF(0, Y0 + QrSize * Sc, Rc[2] - 1, Rc[3] - 1, $FFFFFF);
        GBoxF(0, Y0, X0 - 1, Y0 + QrSize * Sc - 1, $FFFFFF);
        GBoxF(X0 + QrSize * Sc, Y0, Rc[2] - 1, Y0 + QrSize * Sc - 1, $FFFFFF);
        { chaque ligne : suites de modules de meme couleur }
        For Y := 0 To QrSize - 1 Do
        Begin
          X := 0;
          While X < QrSize Do
          Begin
            Fl := QrGet(X, Y);
            K := X;
            While (K + 1 < QrSize) And (QrGet(K + 1, Y) = Fl) Do Inc(K);
            If Fl <> 0 Then C := 0 Else C := $FFFFFF;
            GBoxF(X0 + X * Sc, Y0 + Y * Sc, X0 + (K + 1) * Sc - 1, Y0 + (Y + 1) * Sc - 1, C);
            X := K + 1;
          End;
        End;
        S := Copy(QrText, 1, MaxI(8, (Rc[2] - 16) Div 8));
        TextS(MaxI(8, (Rc[2] - Length(S) * 8) Div 2), Rc[3] - 42, S, $000080);
        S := IStr(Length(QrText)) + ' octets, version ' + IStr((QrSize - 17) Div 4) + ', correction L';
        TextS(MaxI(8, (Rc[2] - Length(S) * 8) Div 2), Rc[3] - 22, S, $606060);
        Dummy := EndPaint(H, LongInt(@PaintS));
      End;
    WM_ERASEBKGND : QrProc := 1;
    WM_KEYDOWN, WM_LBUTTONDOWN : Dummy := PostMessageA(H, WM_CLOSE, 0, 0);
    WM_CLOSE :
      Begin
        If H = QrWnd Then QrWnd := 0;
        Dummy := DestroyWindow(H);
      End;
  Else
    QrProc := DefWindowProcA(H, Msg, WP, LP);
  End;
End;

{ fenetre du code QR de U (titre T) }
Procedure OpenQr(U, T : String);
Var Sw, Sh, W, Ht, Old : LongInt;
Begin
  U := QrUrl(U);
  If U = '' Then Exit;
  If Not QrEncode(U) Then
  Begin
    ShowMsg('Adresse trop longue pour un code QR (271 octets au plus ; celle-ci en a ' + IStr(Length(U)) + ').',
            'Code QR', MB_OK Or MB_WARNING);
    Exit;
  End;
  QrText := U;
  Old := QrWnd; QrWnd := 0;
  If Old <> 0 Then Dummy := DestroyWindow(Old);
  W := MinI(620, MaxI(MaxI(300, (QrSize + 8) * QrScale + 24), Length(U) * 8 + 24));
  Ht := (QrSize + 8) * QrScale + 50 + 30;
  Sw := GetSystemMetrics(SM_CXSCREEN); Sh := GetSystemMetrics(SM_CYSCREEN);
  PutZ(LongInt(@NameZ3), 'PasdowsBrowserQr');
  QrWnd := CreateWindowExA(WS_EX_DLGMODALFRAME, LongInt(@NameZ3), Z('Code QR - ' + Copy(T, 1, 50)),
                           WS_POPUP Or WS_CAPTION Or WS_SYSMENU,
                           MaxI(0, (Sw - W) Div 2), MaxI(0, (Sh - Ht) Div 2), W, Ht, 0, 0, Inst, 0);
  If QrWnd = 0 Then Exit;
  Dummy := ShowWindow(QrWnd, 1);
  Dummy := UpdateWindow(QrWnd);
  Dummy := SetFocus(QrWnd);
  SetStatus('Code QR : ' + U);
End;


Procedure LayoutChildren; Forward;

Function DevTabName(K : LongInt) : String;
Begin
  Case K Of
    DT_INSP : DevTabName := 'Inspecteur';
    DT_DEBUG : DevTabName := 'D' + Chr(130) + 'bogueur';
    DT_STYLE : DevTabName := Chr(144) + 'diteur de style';
    DT_CONSOLE : DevTabName := 'Console';
  Else
    DevTabName := 'R' + Chr(130) + 'seau';
  End;
End;

Function DevTabX(K : LongInt) : LongInt;
Var X, I : LongInt;
Begin
  X := 34;
  For I := 1 To K - 1 Do X := X + Length(DevTabName(I)) * 8 + 18;
  DevTabX := X;
End;

Function DevCollapsed(N : PNode) : Boolean;
Var K : LongInt;
Begin
  DevCollapsed := False;
  For K := 0 To DevColN - 1 Do
    If DevCol[K] = N Then
    Begin
      DevCollapsed := True;
      Exit;
    End;
End;

Procedure DevToggleNode(N : PNode);
Var K, J : LongInt;
Begin
  For K := 0 To DevColN - 1 Do
    If DevCol[K] = N Then
    Begin
      For J := K To DevColN - 2 Do DevCol[J] := DevCol[J + 1];
      Dec(DevColN);
      Exit;
    End;
  If DevColN < 512 Then
  Begin
    DevCol[DevColN] := N;
    Inc(DevColN);
  End;
End;

{ noeud affiche dans l'inspecteur (texte vide et commentaires exclus) }
Function DevShown(N : PNode) : Boolean;
Var K : LongInt;
Begin
  DevShown := False;
  If N^.Kind = NODE_ELEM Then DevShown := True
  Else If N^.Kind = NODE_TEXT Then
    For K := 0 To N^.TLen - 1 Do
      If RdB(N^.Txt + K) > 32 Then
      Begin
        DevShown := True;
        Exit;
      End;
End;

Function DevHasKids(N : PNode) : Boolean;
Var C : PNode;
Begin
  DevHasKids := False;
  If N^.Kind <> NODE_ELEM Then Exit;
  C := N^.First;
  While C <> Nil Do
  Begin
    If DevShown(C) Then
    Begin
      DevHasKids := True;
      Exit;
    End;
    C := C^.Next;
  End;
End;

{ ligne suivante de l'arbre (profondeur Dep) en tenant compte des noeuds replies }
Function DevNextRow(N : PNode; Var Dep : LongInt) : PNode;
Var C : PNode;
Begin
  DevNextRow := Nil;
  If (N^.Kind = NODE_ELEM) And Not DevCollapsed(N) Then
  Begin
    C := N^.First;
    While (C <> Nil) And Not DevShown(C) Do C := C^.Next;
    If C <> Nil Then
    Begin
      Inc(Dep);
      DevNextRow := C;
      Exit;
    End;
  End;
  While N <> Nil Do
  Begin
    C := N^.Next;
    While (C <> Nil) And Not DevShown(C) Do C := C^.Next;
    If C <> Nil Then
    Begin
      DevNextRow := C;
      Exit;
    End;
    N := N^.Parent;
    Dec(Dep);
    If (N = Nil) Or (N = Root) Then Exit;
  End;
End;

Function DevFirstRow : PNode;
Var C : PNode;
Begin
  DevFirstRow := Nil;
  If Root = Nil Then Exit;
  C := Root^.First;
  While (C <> Nil) And Not DevShown(C) Do C := C^.Next;
  DevFirstRow := C;
End;

{ texte d'une ligne de l'inspecteur, en segments colores }
Procedure DevDrawNode(N : PNode; X, Yt : LongInt; Sel : Boolean);
Var P : PAttr; S : String; Ct, Ca, Cv, Cx : LongInt;
Begin
  If Sel Then
  Begin
    Ct := $FFFFFF; Ca := $FFFF80; Cv := $C0FFC0; Cx := $FFFFFF;
  End
  Else
  Begin
    Ct := $000080; Ca := $A04000; Cv := $008000; Cx := $000000;
  End;
  If N^.Kind = NODE_TEXT Then
  Begin
    S := ArGet(N^.Txt, MinI(N^.TLen, 120));
    While (Length(S) > 0) And (S[1] <= ' ') Do Delete(S, 1, 1);
    For Ct := 1 To Length(S) Do If S[Ct] < ' ' Then S[Ct] := ' ';
    TextS(X, Yt, '"' + Copy(S, 1, 90) + '"', Cx);
    Exit;
  End;
  TextS(X, Yt, '<' + N^.Name, Ct);
  X := X + (Length(N^.Name) + 1) * 8;
  P := N^.Attr;
  While (P <> Nil) And (X < 2000) Do
  Begin
    If Copy(P^.Name, 1, 1) <> '#' Then
    Begin
      TextS(X + 8, Yt, P^.Name, Ca);
      X := X + (Length(P^.Name) + 1) * 8;
      S := ArGet(P^.Val, MinI(P^.VLen, 60));
      If P^.VLen > 60 Then S := S + '...';
      TextS(X, Yt, '="', Cx);
      TextS(X + 16, Yt, S, Cv);
      X := X + (Length(S) + 2) * 8;
      TextS(X, Yt, '"', Cx);
      X := X + 8;
    End;
    P := P^.Next;
  End;
  TextS(X, Yt, '>', Ct);
End;

{ proprietes de l'element choisi (colonne de droite de l'inspecteur) }
Procedure DevDrawProps(X0, Yt, Ybot : LongInt);
Var P : PAttr; Cs : PStyle; Y : LongInt; S : String;
Begin
  Y := Yt;
  If DevSel = Nil Then
  Begin
    TextS(X0, Y, 'Choisissez un ' + Chr(130) + 'l' + Chr(130) + 'ment (clic, ou bouton', $606060);
    TextS(X0, Y + 16, 'de s' + Chr(130) + 'lection puis la page).', $606060);
    Exit;
  End;
  If DevSel^.Kind <> NODE_ELEM Then
  Begin
    TextS(X0, Y, 'Noeud texte (' + IStr(DevSel^.TLen) + ' caract' + Chr(138) + 'res)', $000080);
    Exit;
  End;
  TextS(X0, Y, '<' + DevSel^.Name + '>  attributs', $000080);
  Y := Y + 16;
  P := DevSel^.Attr;
  While (P <> Nil) And (Y < Ybot - 16) Do
  Begin
    If Copy(P^.Name, 1, 1) <> '#' Then
    Begin
      TextS(X0 + 8, Y, P^.Name, $A04000);
      TextS(X0 + 8 + (Length(P^.Name) + 1) * 8, Y, Copy(ArGet(P^.Val, MinI(P^.VLen, 40)), 1, 30), $008000);
      Y := Y + 16;
    End;
    P := P^.Next;
  End;
  If Y >= Ybot - 32 Then Exit;
  Y := Y + 4;
  TextS(X0, Y, 'Style calcul' + Chr(130), $000080);
  Y := Y + 16;
  Cs := NodeStyle(DevSel);
  If Cs = Nil Then
  Begin
    TextS(X0 + 8, Y, '(aucune r' + Chr(138) + 'gle CSS)', $606060);
    Exit;
  End;
  If (Cs^.Color >= 0) And (Y < Ybot) Then
  Begin
    TextS(X0 + 8, Y, 'color: #' + Copy(HexStr8(Cs^.Color), 3, 6), 0);
    GBoxF(X0 + 142, Y + 2, X0 + 154, Y + 12, Cs^.Color);
    GBoxO(X0 + 142, Y + 2, X0 + 154, Y + 12, $808080);
    Y := Y + 16;
  End;
  If (Cs^.Back >= 0) And (Y < Ybot) Then
  Begin
    TextS(X0 + 8, Y, 'background: #' + Copy(HexStr8(Cs^.Back), 3, 6), 0);
    GBoxF(X0 + 166, Y + 2, X0 + 178, Y + 12, Cs^.Back);
    GBoxO(X0 + 166, Y + 2, X0 + 178, Y + 12, $808080);
    Y := Y + 16;
  End;
  If (Cs^.Display <> 0) And (Y < Ybot) Then
  Begin
    Case Cs^.Display Of
      1 : S := 'none';
      2 : S := 'block';
    Else
      S := 'inline';
    End;
    TextS(X0 + 8, Y, 'display: ' + S, 0);
    Y := Y + 16;
  End;
  If (Cs^.Size <> 0) And (Y < Ybot) Then
  Begin
    TextS(X0 + 8, Y, 'font-size: ' + IStr(Cs^.Size) + ' (1 ' + Chr(133) + ' 7)', 0);
    Y := Y + 16;
  End;
  If (Cs^.Bold = 1) And (Y < Ybot) Then
  Begin
    TextS(X0 + 8, Y, 'font-weight: bold', 0);
    Y := Y + 16;
  End;
  If (Cs^.Width > 0) And (Y < Ybot) Then
  Begin
    TextS(X0 + 8, Y, 'width: ' + IStr(Cs^.Width) + 'px', 0);
    Y := Y + 16;
  End;
  If (Cs^.MarL >= 0) And (Y < Ybot) Then
  Begin
    TextS(X0 + 8, Y, 'margin-left: ' + IStr(Cs^.MarL) + 'px', 0);
    Y := Y + 16;
  End;
  If (Cs^.PadL >= 0) And (Y < Ybot) Then TextS(X0 + 8, Y, 'padding-left: ' + IStr(Cs^.PadL) + 'px', 0);
End;

{ sources CSS de la page : <style> et <link> charges, dans l'ordre }
Function DevCssCount : LongInt; Forward;
Function DevCssNode(I : LongInt) : PNode; Forward;

Procedure DevCssWalk(N : PNode; Var Cnt : LongInt; Want : LongInt; Var R : PNode);
Var C : PNode;
Begin
  If (N = Nil) Or (R <> Nil) Then Exit;
  C := N^.First;
  While (C <> Nil) And (R = Nil) Do
  Begin
    If C^.Kind = NODE_ELEM Then
    Begin
      If ((C^.Tag = TAG_STYLE) And (C^.First <> Nil)) Or ((C^.Tag = TAG_LINK) And (FindAttr(C, '#css') <> Nil)) Then
      Begin
        If Cnt = Want Then R := C;
        Inc(Cnt);
      End
      Else DevCssWalk(C, Cnt, Want, R);
    End;
    C := C^.Next;
  End;
End;

Function DevCssCount : LongInt;
Var Cnt : LongInt; R : PNode;
Begin
  Cnt := 0; R := Nil;
  DevCssWalk(Root, Cnt, -1, R);
  DevCssCount := Cnt;
End;

Function DevCssNode(I : LongInt) : PNode;
Var Cnt : LongInt; R : PNode;
Begin
  Cnt := 0; R := Nil;
  DevCssWalk(Root, Cnt, I, R);
  DevCssNode := R;
End;

{ texte d'une source (CSS ou script) : adresse, longueur }
Procedure DevSrcText(N : PNode; Var A, L : LongInt);
Var P : PAttr;
Begin
  A := 0; L := 0;
  If N = Nil Then Exit;
  P := FindAttr(N, '#css');
  If P = Nil Then P := FindAttr(N, '#js');
  If P <> Nil Then
  Begin
    A := P^.Val; L := P^.VLen;
  End
  Else If (N^.First <> Nil) And (N^.First^.Kind = NODE_TEXT) Then
  Begin
    A := N^.First^.Txt; L := N^.First^.TLen;
  End;
End;

Function DevSrcName(N : PNode; I : LongInt) : String;
Begin
  If N = Nil Then DevSrcName := ''
  Else If HasAttr(N, 'href') Then DevSrcName := GetAttr(N, 'href')
  Else If HasAttr(N, 'src') Then DevSrcName := GetAttr(N, 'src')
  Else If N^.Tag = TAG_STYLE Then DevSrcName := '<style> n' + Chr(248) + IStr(I + 1)
  Else DevSrcName := '<script> n' + Chr(248) + IStr(I + 1);
End;

Procedure DevScrWalk(N : PNode; Var Cnt : LongInt; Want : LongInt; Var R : PNode);
Var C : PNode;
Begin
  If (N = Nil) Or (R <> Nil) Then Exit;
  C := N^.First;
  While (C <> Nil) And (R = Nil) Do
  Begin
    If C^.Kind = NODE_ELEM Then
    Begin
      If C^.Tag = TAG_SCRIPT Then
      Begin
        If Cnt = Want Then R := C;
        Inc(Cnt);
      End
      Else DevScrWalk(C, Cnt, Want, R);
    End;
    C := C^.Next;
  End;
End;

Function DevScrCount : LongInt;
Var Cnt : LongInt; R : PNode;
Begin
  Cnt := 0; R := Nil;
  DevScrWalk(Root, Cnt, -1, R);
  DevScrCount := Cnt;
End;

Function DevScrNode(I : LongInt) : PNode;
Var Cnt : LongInt; R : PNode;
Begin
  Cnt := 0; R := Nil;
  DevScrWalk(Root, Cnt, I, R);
  DevScrNode := R;
End;

{ ligne K (0..) d'un texte (A, L) : adresse et longueur }
Function DevLineAt(A, L, K : LongInt; Var LA, LL : LongInt) : Boolean;
Var I, N, S : LongInt;
Begin
  DevLineAt := False;
  I := 0; N := 0; S := 0;
  While I <= L Do
  Begin
    If (I = L) Or (RdB(A + I) = 10) Then
    Begin
      If N = K Then
      Begin
        LA := A + S; LL := I - S;
        If (LL > 0) And (RdB(LA + LL - 1) = 13) Then Dec(LL);
        DevLineAt := True;
        Exit;
      End;
      Inc(N);
      S := I + 1;
    End;
    Inc(I);
  End;
End;

Function DevLines(A, L : LongInt) : LongInt;
Var I, N : LongInt;
Begin
  N := 1;
  For I := 0 To L - 1 Do If RdB(A + I) = 10 Then Inc(N);
  If L = 0 Then N := 0;
  DevLines := N;
End;

{ ligne de code coloree (CSS : proprietes et valeurs ; JS : mots-cles,
  chaines, nombres, commentaires) }
Procedure DevCodeLine(X, Yt, A, L, MaxC : LongInt; Js : Boolean);
Var K, S, C, Col, Q : LongInt; W : String;
Begin
  K := 0;
  L := MinI(L, MaxC);
  While K < L Do
  Begin
    S := K;
    C := RdB(A + K);
    If (C = 47) And (K + 1 < L) And ((RdB(A + K + 1) = 47) Or (RdB(A + K + 1) = 42)) Then
    Begin
      K := L; Col := $808080;
    End
    Else If (C = 34) Or (C = 39) Then
    Begin
      Q := C; Inc(K);
      While (K < L) And (RdB(A + K) <> Q) Do Inc(K);
      If K < L Then Inc(K);
      Col := $008000;
    End
    Else If Chr(C) In ['0'..'9'] Then
    Begin
      While (K < L) And (Chr(RdB(A + K)) In ['0'..'9', '.', 'x', 'a'..'f', '%']) Do Inc(K);
      Col := $008080;
    End
    Else If (Chr(C Or $20) In ['a'..'z']) Or (C = 95) Or (C = 36) Or (C = 45) Or (C = 35) Then
    Begin
      While (K < L) And ((Chr(RdB(A + K) Or $20) In ['a'..'z', '0'..'9']) Or (RdB(A + K) In [95, 36, 45, 35])) Do Inc(K);
      W := ArGet(A + S, MinI(K - S, 20));
      Col := 0;
      If Js Then
      Begin
        If (W = 'var') Or (W = 'let') Or (W = 'const') Or (W = 'function') Or (W = 'return') Or (W = 'if') Or
           (W = 'else') Or (W = 'for') Or (W = 'while') Or (W = 'do') Or (W = 'new') Or (W = 'this') Or
           (W = 'typeof') Or (W = 'true') Or (W = 'false') Or (W = 'null') Or (W = 'undefined') Or
           (W = 'try') Or (W = 'catch') Or (W = 'throw') Or (W = 'switch') Or (W = 'case') Or (W = 'break') Or
           (W = 'continue') Or (W = 'document') Or (W = 'window') Or (W = 'console') Then Col := $0000C0;
      End
      Else
      Begin
        { propriete "nom:" ; selecteurs }
        Q := K;
        While (Q < L) And (RdB(A + Q) = 32) Do Inc(Q);
        If (Q < L) And (RdB(A + Q) = 58) Then Col := $A00000 Else Col := $800080;
      End;
    End
    Else
    Begin
      Inc(K);
      If Chr(C) In ['{', '}', ';', ':', '(', ')', '=', '+', '-', '*', '<', '>', '!', '&', '|'] Then Col := $A04000
      Else Col := 0;
    End;
    If K > S Then TextAt(X + S * 8, Yt, 1, 0, Col, A + S, K - S);
  End;
End;

Procedure DevUpdateSb(Vis : LongInt);
Var Mx : LongInt;
Begin
  If DevSb = 0 Then Exit;
  Mx := MaxI(0, DevTotal - Vis);
  If DevTop[DevTab] > Mx Then DevTop[DevTab] := Mx;
  If DevTop[DevTab] < 0 Then DevTop[DevTab] := 0;
  Dummy := SetScrollRange(DevSb, SB_CTL, 0, Mx, 0);
  Dummy := SetScrollPos(DevSb, SB_CTL, DevTop[DevTab], 1);
  Dummy := EnableWindow(DevSb, Ord(Mx > 0));
End;

{ panneau des outils : onglets en haut, contenu (Ct : haut, Cb : bas) }
Procedure DevPaint(H : LongInt);
Var Rc : Array[0..3] Of LongInt;
    W, Ht, K, X, Y, Ct, Cb, Vis, Dep, Row, A, L, LA, LL, LeftW, Cnt, Kd, C, D : LongInt;
    N : PNode; S, T : String; Done : Boolean;
Begin
  D := BeginPaint(H, LongInt(@PaintS));
  If D = 0 Then Exit;
  DrawBegin(D);
  Dummy := GetClientRect(H, LongInt(@Rc));
  W := Rc[2] - SCW; Ht := Rc[3];
  GBoxF(0, 0, Rc[2], Ht, FACE);
  { barre des onglets : bouton de selection, onglets, fermeture }
  GLn(0, 0, Rc[2] - 1, 0, $FFFFFF);
  If DevPick Then GBoxF(4, 3, 26, 20, $000080) Else GBoxF(4, 3, 26, 20, FACE);
  Bevel(4, 3, 26, 20, Not DevPick);
  If DevPick Then C := $FFFFFF Else C := 0;
  GBoxO(9, 8, 19, 15, C);
  GLn(16, 12, 22, 18, C); GLn(17, 12, 23, 18, C);
  For K := 1 To 5 Do
  Begin
    X := DevTabX(K);
    If K = DevTab Then
    Begin
      GBoxF(X, 1, X + Length(DevTabName(K)) * 8 + 12, DEV_TABH - 2, $FFFFFF);
      Bevel(X, 1, X + Length(DevTabName(K)) * 8 + 12, DEV_TABH - 2, True);
    End
    Else Bevel(X, 2, X + Length(DevTabName(K)) * 8 + 12, DEV_TABH - 4, True);
    TextS(X + 6, 3, DevTabName(K), 0);
  End;
  Btn95(Rc[2] - 22, 3, Rc[2] - 4, 20, False);
  TextS(Rc[2] - 17, 4, 'x', 0);
  { zone de contenu }
  Ct := DEV_TABH + 1;
  If DevTab = DT_CONSOLE Then Cb := Ht - 31 Else Cb := Ht - 3;
  GBoxF(2, Ct, W - 1, Cb, $FFFFFF);
  Sunken(1, Ct - 1, W, Cb + 1);
  Vis := MaxI(1, (Cb - Ct - 4) Div DEV_ROWH);
  Y := Ct + 2;
  DevRowN := 0;
  Case DevTab Of
    DT_INSP :
      Begin
        LeftW := MaxI(200, (W * 3) Div 5);
        N := DevFirstRow; Dep := 0; Row := 0; DevTotal := 0;
        While N <> Nil Do
        Begin
          If (Row >= DevTop[DT_INSP]) And (DevRowN < Vis) And (DevRowN < 80) Then
          Begin
            X := 8 + Dep * 16;
            If N = DevSel Then GBoxF(3, Y, LeftW - 4, Y + DEV_ROWH - 1, $000080);
            If DevHasKids(N) Then
            Begin
              If DevCollapsed(N) Then T := '+' Else T := '-';
              If N = DevSel Then C := $FFFFFF Else C := $606060;
              TextS(X, Y, T, C);
            End;
            DevDrawNode(N, X + 12, Y, N = DevSel);
            DevRowNode[DevRowN] := N; DevRowX[DevRowN] := X;
            Inc(DevRowN);
            Y := Y + DEV_ROWH;
          End;
          Inc(Row);
          N := DevNextRow(N, Dep);
        End;
        DevTotal := Row;
        { colonne des proprietes }
        GBoxF(LeftW, Ct + 1, W - 2, Cb - 1, $F0F0F0);
        GLn(LeftW, Ct + 1, LeftW, Cb - 1, $808080);
        DevDrawProps(LeftW + 8, Ct + 2, Cb - 2);
        If Root = Nil Then TextS(8, Ct + 2, '(pas de document HTML)', $606060);
      End;
    DT_DEBUG :
      Begin
        { etat, puis liste des scripts et code du script choisi }
        S := 'Scripts : ' + IStr(DevScrCount) + '   fonctions : ' + IStr(JsFuncN) + '   erreurs : ' + IStr(JsErrCount);
        If Not JsReady Then S := 'JavaScript indisponible';
        TextS(8, Y, S, $000080);
        Y := Y + DEV_ROWH;
        If JsLastErr <> '' Then TextS(8, Y, Copy('Derni' + Chr(138) + 're erreur : ' + JsLastErr, 1, (W - 16) Div 8), $C00000)
        Else TextS(8, Y, 'Aucune erreur JavaScript.', $008000);
        Y := Y + DEV_ROWH + 4;
        LeftW := MinI(260, MaxI(160, W Div 4));
        GLn(3, Y - 2, W - 2, Y - 2, $808080);
        GLn(LeftW, Y - 2, LeftW, Cb - 1, $808080);
        Cnt := DevScrCount;
        If DevScrSel >= Cnt Then DevScrSel := 0;
        For K := 0 To MinI(Cnt, 40) - 1 Do
          If Y + (K + 1) * DEV_ROWH < Cb - 2 Then
          Begin
            N := DevScrNode(K);
            S := Copy(DevSrcName(N, K), 1, (LeftW - 12) Div 8);
            If K = DevScrSel Then
            Begin
              GBoxF(3, Y + K * DEV_ROWH, LeftW - 2, Y + K * DEV_ROWH + DEV_ROWH - 1, $000080);
              TextS(6, Y + K * DEV_ROWH, S, $FFFFFF);
            End
            Else TextS(6, Y + K * DEV_ROWH, S, 0);
          End;
        If Cnt = 0 Then TextS(8, Y, '(aucun script)', $606060);
        N := DevScrNode(DevScrSel);
        DevSrcText(N, A, L);
        DevTotal := DevLines(A, L);
        Vis := MaxI(1, (Cb - 4 - Y) Div DEV_ROWH);
        For K := 0 To Vis - 1 Do
          If DevLineAt(A, L, DevTop[DT_DEBUG] + K, LA, LL) Then
          Begin
            S := IStr(DevTop[DT_DEBUG] + K + 1);
            While Length(S) < 4 Do S := ' ' + S;
            TextS(LeftW + 4, Y + K * DEV_ROWH, S, $909090);
            DevCodeLine(LeftW + 44, Y + K * DEV_ROWH, LA, LL, MaxI(1, (W - LeftW - 50) Div 8), True);
          End;
      End;
    DT_STYLE :
      Begin
        LeftW := MinI(260, MaxI(160, W Div 4));
        GLn(LeftW, Ct + 1, LeftW, Cb - 1, $808080);
        Cnt := DevCssCount;
        If DevSrcSel >= Cnt Then DevSrcSel := 0;
        For K := 0 To MinI(Cnt, 40) - 1 Do
          If Y + (K + 1) * DEV_ROWH < Cb - 2 Then
          Begin
            N := DevCssNode(K);
            S := Copy(DevSrcName(N, K), 1, (LeftW - 12) Div 8);
            If K = DevSrcSel Then
            Begin
              GBoxF(3, Y + K * DEV_ROWH, LeftW - 2, Y + K * DEV_ROWH + DEV_ROWH - 1, $000080);
              TextS(6, Y + K * DEV_ROWH, S, $FFFFFF);
            End
            Else TextS(6, Y + K * DEV_ROWH, S, 0);
          End;
        If Cnt = 0 Then TextS(8, Y, 'Aucune feuille CSS', $606060)
        Else TextS(6, Cb - 18, 'Double clic : modifier', $606060);
        N := DevCssNode(DevSrcSel);
        DevSrcText(N, A, L);
        DevTotal := DevLines(A, L);
        For K := 0 To Vis - 1 Do
          If DevLineAt(A, L, DevTop[DT_STYLE] + K, LA, LL) Then
          Begin
            If DevTop[DT_STYLE] + K = DevEditLine Then
              GBoxF(LeftW + 1, Y + K * DEV_ROWH, W - 2, Y + K * DEV_ROWH + DEV_ROWH - 1, $FFFFC0);
            S := IStr(DevTop[DT_STYLE] + K + 1);
            While Length(S) < 4 Do S := ' ' + S;
            TextS(LeftW + 4, Y + K * DEV_ROWH, S, $909090);
            DevCodeLine(LeftW + 44, Y + K * DEV_ROWH, LA, LL, MaxI(1, (W - LeftW - 50) Div 8), False);
          End;
      End;
    DT_CONSOLE :
      Begin
        DevTotal := JsConN;
        { dernieres lignes en bas (la barre de defilement remonte) }
        Cnt := Vis;
        K := MaxI(0, JsConN - Cnt - DevTop[DT_CONSOLE]);
        While (K < JsConN - DevTop[DT_CONSOLE]) And (Y + DEV_ROWH <= Cb + 1) Do
        Begin
          S := JsConLine(K);
          Kd := JsConKindOf(K);
          Case Kd Of
            1 :
              Begin
                GBoxF(3, Y, W - 2, Y + DEV_ROWH - 1, $FFF0F0);
                TextS(6, Y, Chr(19) + ' ' + Copy(S, 1, (W - 30) Div 8), $C00000);
              End;
            2 : TextS(6, Y, '>> ' + Copy(S, 1, (W - 40) Div 8), $0000C0);
            3 : TextS(6, Y, '<- ' + Copy(S, 1, (W - 40) Div 8), $606060);
            4 :
              Begin
                GBoxF(3, Y, W - 2, Y + DEV_ROWH - 1, $FFFFE0);
                TextS(6, Y, '! ' + Copy(S, 1, (W - 30) Div 8), $806000);
              End;
          Else
            TextS(6, Y, Copy(S, 1, (W - 16) Div 8), 0);
          End;
          Y := Y + DEV_ROWH;
          Inc(K);
        End;
        If JsConN = 0 Then
          TextS(8, Ct + 2, 'Console JavaScript : tapez une expression puis Entr' + Chr(130) + 'e (' + Chr(24) +
                Chr(25) + ' : historique).', $606060);
        TextS(6, Ht - 23, '>>', $0000C0);
      End;
    DT_NET :
      Begin
        { colonnes }
        GBoxF(3, Y, W - 2, Y + DEV_ROWH - 1, $E0E0E0);
        TextS(6, Y, Chr(144) + 'tat', 0); TextS(56, Y, 'M' + Chr(130) + 'th.', 0);
        TextS(106, Y, 'Domaine', 0); TextS((W * 35) Div 100, Y, 'Fichier', 0);
        TextS((W * 62) Div 100, Y, 'Type', 0); TextS((W * 76) Div 100, Y, 'Taille', 0);
        TextS((W * 88) Div 100, Y, 'Dur' + Chr(130) + 'e', 0);
        Y := Y + DEV_ROWH;
        DevTotal := NetN;
        A := 0; L := 0;
        For K := 0 To NetN - 1 Do
        Begin
          A := A + NetSize[K];
          L := L + NetMs[K];
        End;
        K := DevTop[DT_NET];
        While (K < NetN) And (Y + 2 * DEV_ROWH <= Cb - 2) Do
        Begin
          If K = DevNetSel Then GBoxF(3, Y, W - 2, Y + DEV_ROWH - 1, $D0D8FF);
          If NetStat[K] >= 400 Then C := $C00000 Else If NetStat[K] >= 300 Then C := $806000 Else C := $008000;
          If NetStat[K] <= 0 Then S := 'err.' Else S := IStr(NetStat[K]);
          TextS(6, Y, S, C);
          TextS(56, Y, NetMeth[K], 0);
          S := NetUrl[K];
          T := '';
          If Pos('://', S) > 0 Then
          Begin
            T := Copy(S, Pos('://', S) + 3, 255);
            If Pos('/', T) > 0 Then
            Begin
              S := Copy(T, Pos('/', T), 255);
              T := Copy(T, 1, Pos('/', T) - 1);
            End
            Else S := '/';
          End;
          If Pos('?', S) > 0 Then S := Copy(S, 1, Pos('?', S) - 1);
          { dernier segment du chemin (garde le / final d'un dossier) }
          Done := False;
          While (Pos('/', S) > 0) And Not Done Do
            If Pos('/', S) = Length(S) Then Done := True
            Else Delete(S, 1, Pos('/', S));
          TextS(106, Y, Copy(T, 1, MaxI(1, ((W * 35) Div 100 - 110) Div 8)), 0);
          TextS((W * 35) Div 100, Y, Copy(S, 1, MaxI(1, ((W * 27) Div 100 - 4) Div 8)), $000080);
          TextS((W * 62) Div 100, Y, Copy(NetType[K], 1, MaxI(1, ((W * 14) Div 100 - 4) Div 8)), $606060);
          If NetSize[K] >= 10240 Then S := IStr(NetSize[K] Div 1024) + ' Ko' Else S := IStr(NetSize[K]) + ' o';
          TextS((W * 76) Div 100, Y, S, 0);
          TextS((W * 88) Div 100, Y, IStr(NetMs[K]) + ' ms', 0);
          Y := Y + DEV_ROWH;
          Inc(K);
        End;
        S := IStr(NetN) + ' requ' + Chr(136) + 'te(s), ' + IStr((A + 512) Div 1024) + ' Ko, ' + IStr(L) + ' ms';
        GBoxF(3, Cb - 2 - DEV_ROWH, W - 2, Cb - 2, $E0E0E0);
        TextS(6, Cb - 1 - DEV_ROWH, S, $000080);
      End;
  End;
  DevUpdateSb(Vis);
  Dummy := EndPaint(H, LongInt(@PaintS));
End;

Procedure DevRedraw;
Begin
  If DevOpen And (DevWin <> 0) Then Dummy := InvalidateRect(DevWin, 0, 0);
End;

{ position du champ de saisie : console (en bas) ou ligne de style modifiee }
Procedure DevPlaceInput;
Var Rc : Array[0..3] Of LongInt; W, LeftW, Y : LongInt;
Begin
  If DevIn = 0 Then Exit;
  Dummy := GetClientRect(DevWin, LongInt(@Rc));
  W := Rc[2] - SCW;
  If DevTab = DT_CONSOLE Then
  Begin
    Dummy := MoveWindow(DevIn, 28, Rc[3] - 26, MaxI(40, W - 34), 22, 1);
    Dummy := ShowWindow(DevIn, 5);
  End
  Else If (DevTab = DT_STYLE) And (DevEditLine >= 0) Then
  Begin
    LeftW := MinI(260, MaxI(160, W Div 4));
    Y := DEV_TABH + 3 + (DevEditLine - DevTop[DT_STYLE]) * DEV_ROWH - 3;
    Dummy := MoveWindow(DevIn, LeftW + 42, MaxI(DEV_TABH + 1, Y), MaxI(40, W - LeftW - 46), 22, 1);
    Dummy := ShowWindow(DevIn, 5);
  End
  Else Dummy := ShowWindow(DevIn, 0);
End;

Procedure DevSetTab(K : LongInt);
Begin
  DevTab := K;
  DevEditLine := -1;
  If K <> DT_INSP Then DevPick := False;
  DevPlaceInput;
  If K = DT_CONSOLE Then
  Begin
    Dummy := SetWindowTextA(DevIn, Z(''));
    Dummy := SetFocus(DevIn);
  End;
  DevRedraw;
  RedrawView;
End;

Procedure DevShow(On : Boolean);
Begin
  If On = DevOpen Then
  Begin
    If On Then DevRedraw;
    Exit;
  End;
  DevOpen := On;
  If Not On Then
  Begin
    DevPick := False;
    If DevWin <> 0 Then Dummy := ShowWindow(DevWin, 0);
    Dummy := SetFocus(View);
  End
  Else If DevWin <> 0 Then Dummy := ShowWindow(DevWin, 5);
  LayoutChildren;
  Relayout;
  RedrawView;
  Dummy := InvalidateRect(MainWnd, 0, 0);
  If On Then DevSetTab(DevTab);
End;

{ element choisi dans la page (selecteur) : ses parents sont deplies et
  sa ligne devient visible }
Procedure DevSelect(N : PNode);
Var P, R : PNode; Row, Dep : LongInt;
Begin
  DevSel := N;
  If N = Nil Then Exit;
  P := N^.Parent;
  While P <> Nil Do
  Begin
    If DevCollapsed(P) Then DevToggleNode(P);
    P := P^.Parent;
  End;
  { rang de la ligne }
  R := DevFirstRow; Dep := 0; Row := 0;
  While (R <> Nil) And (R <> N) Do
  Begin
    Inc(Row);
    R := DevNextRow(R, Dep);
  End;
  If R = N Then DevTop[DT_INSP] := MaxI(0, Row - 3);
  DevRedraw;
  RedrawView;
End;

Procedure DevPicked(N : PNode);
Begin
  DevPick := False;
  If N = Nil Then N := Root;
  DevSetTab(DT_INSP);
  DevSelect(N);
  If N <> Nil Then SetStatus('Inspecteur : <' + N^.Name + '>');
End;

{ modification d'une ligne d'une feuille de style : nouveau texte dans
  l'arene, styles recalcules, nouvelle mise en page }
Procedure DevApplyLine(Txt : String);
Var N, C : PNode; A, L, LA, LL, D, P : LongInt;
Begin
  N := DevCssNode(DevSrcSel);
  If (N = Nil) Or (DevEditLine < 0) Then Exit;
  DevSrcText(N, A, L);
  If Not DevLineAt(A, L, DevEditLine, LA, LL) Then Exit;
  D := ArAlloc(L - LL + Length(Txt) + 1);
  If D = 0 Then Exit;
  P := LA - A;
  MemCopy(A, D, P);
  If Length(Txt) > 0 Then MemCopy(LongInt(@Txt[1]), D + P, Length(Txt));
  MemCopy(LA + LL, D + P + Length(Txt), L - P - LL);
  L := L - LL + Length(Txt);
  If FindAttr(N, '#css') <> Nil Then JsSetAttr(N, '#css', D, L)
  Else If (N^.First <> Nil) And (N^.First^.Kind = NODE_TEXT) Then
  Begin
    N^.First^.Txt := D; N^.First^.TLen := L;
  End;
  { styles recalcules : caches des noeuds remis a zero }
  C := Root;
  While C <> Nil Do
  Begin
    C^.Css := 0;
    C := NextInDoc(C);
  End;
  NRules := 0;
  MediaW := MaxI(80, VW); MediaDW := GetSystemMetrics(0);
  CollectStyles(Root);
  ScanBg(Root);
  Inc(LayGen);
  Relayout;
  SetStatus('Style appliqu' + Chr(130) + ' (' + IStr(NRules) + ' r' + Chr(138) + 'gles)');
End;

Procedure DevEnter;
Var S : String; K : LongInt;
Begin
  Dummy := GetWindowTextA(DevIn, LongInt(@TxtBuf), 250);
  S := GetZ(LongInt(@TxtBuf));
  If DevTab = DT_CONSOLE Then
  Begin
    If TrimS(S) = '' Then Exit;
    If DevHistN < 20 Then Inc(DevHistN) Else
      For K := 0 To 18 Do DevHist[K] := DevHist[K + 1];
    DevHist[DevHistN - 1] := S;
    DevHistPos := DevHistN;
    SetJsPage;
    JsConsoleEval(S);
    Dummy := SetWindowTextA(DevIn, Z(''));
    DevTop[DT_CONSOLE] := 0;
    JsAfterRun;
    DevRedraw;
  End
  Else If (DevTab = DT_STYLE) And (DevEditLine >= 0) Then
  Begin
    DevApplyLine(S);
    DevEditLine := -1;
    DevPlaceInput;
    DevRedraw;
  End;
End;

Procedure DevClick(X, Y : LongInt; Dbl : Boolean);
Var Rc : Array[0..3] Of LongInt; W, K, Row, LeftW, A, L, LA, LL : LongInt; N : PNode;
Begin
  Dummy := GetClientRect(DevWin, LongInt(@Rc));
  W := Rc[2] - SCW;
  If Y < DEV_TABH Then
  Begin
    { barre des onglets }
    If X < 30 Then
    Begin
      DevPick := Not DevPick;
      If DevPick Then
      Begin
        DevTab := DT_INSP;
        SetStatus('Cliquez un ' + Chr(130) + 'l' + Chr(130) + 'ment de la page pour l''inspecter');
      End;
      DevSetTab(DevTab);
      Exit;
    End;
    If X > Rc[2] - 24 Then
    Begin
      DevShow(False);
      Exit;
    End;
    For K := 1 To 5 Do
      If (X >= DevTabX(K)) And (X <= DevTabX(K) + Length(DevTabName(K)) * 8 + 12) Then DevSetTab(K);
    Exit;
  End;
  Row := (Y - DEV_TABH - 3) Div DEV_ROWH;
  Case DevTab Of
    DT_INSP :
      If (Row >= 0) And (Row < DevRowN) Then
      Begin
        N := DevRowNode[Row];
        If (X >= DevRowX[Row] - 2) And (X < DevRowX[Row] + 10) And DevHasKids(N) Then DevToggleNode(N)
        Else If Dbl And DevHasKids(N) Then DevToggleNode(N);
        DevSel := N;
        DevRedraw;
        RedrawView;
      End;
    DT_DEBUG :
      Begin
        LeftW := MinI(260, MaxI(160, W Div 4));
        If X < LeftW Then
        Begin
          K := (Y - DEV_TABH - 3 - 2 * DEV_ROWH - 4) Div DEV_ROWH;
          If (Y >= DEV_TABH + 3 + 2 * DEV_ROWH + 4) And (K >= 0) And (K < DevScrCount) Then
          Begin
            DevScrSel := K;
            DevTop[DT_DEBUG] := 0;
            DevRedraw;
          End;
        End;
      End;
    DT_STYLE :
      Begin
        LeftW := MinI(260, MaxI(160, W Div 4));
        If X < LeftW Then
        Begin
          If (Row >= 0) And (Row < DevCssCount) Then
          Begin
            DevSrcSel := Row;
            DevTop[DT_STYLE] := 0;
            DevEditLine := -1;
            DevPlaceInput;
            DevRedraw;
          End;
        End
        Else If Dbl Then
        Begin
          { modifier la ligne }
          N := DevCssNode(DevSrcSel);
          DevSrcText(N, A, L);
          If DevLineAt(A, L, DevTop[DT_STYLE] + Row, LA, LL) Then
          Begin
            DevEditLine := DevTop[DT_STYLE] + Row;
            Dummy := SetWindowTextA(DevIn, Z(ArGet(LA, MinI(LL, 250))));
            DevPlaceInput;
            Dummy := SetFocus(DevIn);
            DevRedraw;
          End;
        End;
      End;
    DT_CONSOLE : Dummy := SetFocus(DevIn);
    DT_NET :
      Begin
        K := DevTop[DT_NET] + Row - 1;
        If (K >= 0) And (K < NetN) Then
        Begin
          DevNetSel := K;
          SetStatus(NetMeth[K] + ' ' + NetUrl[K] + '  (' + IStr(NetStat[K]) + ', ' + NetType[K] + ')');
          DevRedraw;
        End;
      End;
  End;
End;

{ touches des outils (panneau ou champ de saisie) ; vrai si traitee }
Function DevKey(Vk : LongInt) : Boolean;
Begin
  DevKey := True;
  If Vk = VK_RETURN Then DevEnter
  Else If Vk = VK_ESCAPE Then
  Begin
    If DevEditLine >= 0 Then
    Begin
      DevEditLine := -1;
      DevPlaceInput;
      DevRedraw;
    End
    Else DevShow(False);
  End
  Else If Vk = VK_F12 Then DevShow(False)
  Else If (DevTab = DT_CONSOLE) And ((Vk = VK_UP) Or (Vk = VK_DOWN)) Then
  Begin
    { historique des commandes }
    If (Vk = VK_UP) And (DevHistPos > 0) Then Dec(DevHistPos);
    If (Vk = VK_DOWN) And (DevHistPos < DevHistN) Then Inc(DevHistPos);
    If DevHistPos < DevHistN Then Dummy := SetWindowTextA(DevIn, Z(DevHist[DevHistPos]))
    Else Dummy := SetWindowTextA(DevIn, Z(''));
  End
  Else DevKey := False;
End;

Function DevProc(H, Msg, WP, LP : LongInt) : LongInt; stdcall;
Var Cmd, Vis : LongInt;
Begin
  DevProc := 0;
  Case Msg Of
    WM_PAINT : DevPaint(H);
    WM_ERASEBKGND : DevProc := 1;
    WM_LBUTTONDOWN, WM_LBUTTONDBLCLK :
      Begin
        If DevTab <> DT_CONSOLE Then Dummy := SetFocus(H);
        DevClick(S16(LP), S16(LP Shr 16), Msg = WM_LBUTTONDBLCLK);
      End;
    WM_VSCROLL :
      Begin
        Cmd := WP And $FFFF;
        Vis := MaxI(1, (DevH - DEV_TABH - 34) Div DEV_ROWH);
        Case Cmd Of
          SB_LINEUP : Dec(DevTop[DevTab]);
          SB_LINEDOWN : Inc(DevTop[DevTab]);
          SB_PAGEUP : DevTop[DevTab] := DevTop[DevTab] - Vis;
          SB_PAGEDOWN : DevTop[DevTab] := DevTop[DevTab] + Vis;
          SB_THUMBTRACK, SB_THUMBPOSITION : DevTop[DevTab] := (WP Shr 16) And $FFFF;
        Else
          Exit;
        End;
        If DevTop[DevTab] < 0 Then DevTop[DevTab] := 0;
        DevEditLine := -1;
        DevPlaceInput;
        DevRedraw;
      End;
    WM_KEYDOWN :
      If Not DevKey(WP) Then
      Begin
        If WP = VK_UP Then
        Begin
          Dec(DevTop[DevTab]);
          DevRedraw;
        End
        Else If WP = VK_DOWN Then
        Begin
          Inc(DevTop[DevTab]);
          DevRedraw;
        End
        Else If Not MainKey(WP) Then DevProc := DefWindowProcA(H, Msg, WP, LP);
      End;
    WM_SIZE :
      Begin
        If DevSb <> 0 Then
          Dummy := MoveWindow(DevSb, (LP And $FFFF) - SCW, DEV_TABH + 1, SCW,
                              MaxI(10, ((LP Shr 16) And $FFFF) - DEV_TABH - 3), 1);
        DevPlaceInput;
      End;
  Else
    DevProc := DefWindowProcA(H, Msg, WP, LP);
  End;
End;

{ champ de saisie des outils (EDIT sous-classe) : Entree, Echap,
  historique de la console }
Function DevInProc(H, Msg, WP, LP : LongInt) : LongInt; stdcall;
Begin
  DevInProc := 0;
  If (Msg = WM_KEYDOWN) And ((WP = VK_RETURN) Or (WP = VK_ESCAPE) Or (WP = VK_F12) Or
     ((DevTab = DT_CONSOLE) And ((WP = VK_UP) Or (WP = VK_DOWN)))) Then
  Begin
    Dummy := Ord(DevKey(WP));
    Exit;
  End;
  If (Msg = WM_KEYDOWN) And ((WP = VK_F5) Or (WP = VK_F1)) Then
  Begin
    Dummy := Ord(MainKey(WP));
    Exit;
  End;
  If (Msg = WM_CHAR) And ((WP = 13) Or (WP = 27)) Then Exit;
  DevInProc := CallWindowProcA(DevInOldProc, H, Msg, WP, LP);
End;

Procedure DevCreate;
Begin
  If DevWin <> 0 Then Exit;
  PutZ(LongInt(@NameZ3), 'PasdowsBrowserDev');
  DevWin := CreateWindowExA(0, LongInt(@NameZ3), Z(''), WS_CHILD Or WS_CLIPCHILDREN, 0, 0, 100, 100,
                            MainWnd, 30, Inst, 0);
  If DevWin = 0 Then Exit;
  PutZ(LongInt(@NameZ3), 'EDIT');
  DevIn := CreateWindowExA(0, LongInt(@NameZ3), Z(''), WS_CHILD Or WS_BORDER Or WS_TABSTOP Or ES_AUTOHSCROLL,
                           0, 0, 100, 22, DevWin, ID_DEVIN, Inst, 0);
  Dummy := SendMessageA(DevIn, EM_LIMITTEXT, 250, 0);
  DevInOldProc := SetWindowLongA(DevIn, GWL_WNDPROC, LongInt(@DevInProc));
  PutZ(LongInt(@NameZ3), 'SCROLLBAR');
  DevSb := CreateWindowExA(0, LongInt(@NameZ3), Z(''), WS_CHILD Or WS_VISIBLE Or SBS_VERT, 0, 0, SCW, 100,
                           DevWin, ID_DEVSB, Inst, 0);
End;

{ ==================================================================== }
{ Fenetre principale                                                    }
{ ==================================================================== }

Procedure LayoutChildren;
Var Rc : Array[0..3] Of LongInt; Ct : LongInt;
Begin
  Dummy := GetClientRect(MainWnd, LongInt(@Rc));
  CW := Rc[2]; CH := Rc[3];
  Ct := TBH + ADH;
  VW := MaxI(40, CW - SCW - 4); VH := MaxI(40, CH - Ct - SBH - 2);
  { outils de developpement : panneau sous la page (1/3 de la hauteur) }
  DevH := 0;
  If DevOpen And (DevWin <> 0) Then
  Begin
    DevH := MinI(300, MaxI(170, CH Div 3));
    If VH - DevH < 60 Then DevH := MaxI(0, VH - 60);
    VH := VH - DevH;
    Dummy := MoveWindow(DevWin, 2, Ct + VH, CW - 4, DevH, 1);
  End;
  Dummy := MoveWindow(UrlEf, 84, TBH + 4, MaxI(60, CW - 84 - 76), 22, 1);
  Dummy := MoveWindow(GoBtn, CW - 68, TBH + 2, 62, 25, 1);
  Dummy := MoveWindow(View, 2, Ct, VW, VH, 1);
  Dummy := MoveWindow(VScroll, 2 + VW, Ct, SCW, VH, 1);
End;

Procedure CheckItem(Id : LongInt; On : Boolean);
Begin
  If MenuView = 0 Then Exit;
  If On Then Dummy := CheckMenuItem(MenuView, Id, MF_BYCOMMAND Or MF_CHECKED)
  Else Dummy := CheckMenuItem(MenuView, Id, MF_BYCOMMAND);
End;

Procedure GoTyped;
Var S : String;
Begin
  Dummy := GetWindowTextA(UrlEf, LongInt(@TxtBuf), 250);
  S := TrimS(GetZ(LongInt(@TxtBuf)));
  If S <> '' Then
  Begin
    Navigate(S, '', True);
    Dummy := SetFocus(View);
  End;
End;

{ adresse copiee dans le presse-papiers (CF_TEXT) }
Procedure CopyText(S : String);
Var H, P : LongInt;
Begin
  H := GlobalAlloc(GMEM_MOVEABLE, Length(S) + 1);
  If H = 0 Then Exit;
  P := GlobalLock(H);
  If P = 0 Then Exit;
  PutZ(P, S);
  Dummy := GlobalUnlock(H);
  If OpenClipboard(MainWnd) = 0 Then Exit;
  Dummy := EmptyClipboard;
  Dummy := SetClipboardData(CF_TEXT, H);
  Dummy := CloseClipboard;
End;

Procedure Command(Id : LongInt);
Var S : String;
Begin
  Case Id Of
    CM_OPENURL :
      OpenInput(DM_URL, 'Ouvrir une adresse', 'Adresse de la page (http://..., https://..., file:///C:/..., ' +
                'about:home) :', CurUrl);
    CM_OPENFILE :
      Begin
        S := '';
        If FileDialog(False, 'Ouvrir un fichier', S) Then
        Begin
          While Pos('\', S) > 0 Do S[Pos('\', S)] := '/';
          Navigate('file:///' + S, '', True);
        End;
      End;
    CM_SAVE :
      Begin
        S := DefaultSaveName;
        If FileDialog(True, 'Enregistrer la page sous', S) Then SaveAs(S);
      End;
    CM_QUIT : Dummy := PostMessageA(MainWnd, WM_CLOSE, 0, 0);
    CM_BACK : GoBack;
    CM_FORWARD : GoForward;
    CM_RELOAD : If CurUrl <> '' Then Navigate(CurUrl, '', False);
    CM_STOP : StopLoading;
    CM_HOME : Navigate(HomeUrl, '', True);
    CM_SOURCE :
      { va et vient entre la page et son code source (view-source:) }
      If StartsWith(CurUrl, 'view-source:') Then Navigate(Copy(CurUrl, 13, 255), '', True)
      Else If CurUrl <> '' Then Navigate('view-source:' + CurUrl, '', True);
    CM_IMAGES :
      Begin
        LoadImages := Not LoadImages;
        CheckItem(CM_IMAGES, LoadImages);
        If LoadImages Then PrfPut('BROWSER', 'IMAGES', '') Else PrfPut('BROWSER', 'IMAGES', '0');
        If LoadImages And (FBusy = 0) Then
        Begin
          ImgNext := 0;
          NextImage;
        End;
      End;
    CM_QR :
      If StartsWith(CurUrl, 'view-source:') Then OpenQr(Copy(CurUrl, 13, 255), DocTitle)
      Else OpenQr(CurUrl, DocTitle);
    CM_OPENLINK : If CtxLink <> '' Then Navigate(CtxLink, '', True);
    CM_DEVTOOLS :
      Begin
        DevCreate;
        DevShow(Not DevOpen);
      End;
    CM_INSPECT :
      Begin
        { "Inspecter" du menu contextuel : l'element sous le pointeur }
        DevCreate;
        DevShow(True);
        DevPicked(CtxElem);
      End;
    CM_QRLINK : If CtxLink <> '' Then OpenQr(CtxLink, CtxLink);
    CM_COPYLINK :
      If CtxLink <> '' Then
      Begin
        CopyText(CtxLink);
        SetStatus('Adresse copi' + Chr(130) + 'e : ' + CtxLink);
      End;
    CM_ADDMARK : AddMark;
    CM_MARKS : OpenList(DM_MARKS, 'Signets');
    CM_HIST0 : OpenList(DM_HIST, 'Historique');
    CM_SETHOME :
      Begin
        PrfPut('BROWSER', 'ACCUEIL', CurUrl);
        SetStatus('Page d''accueil : ' + CurUrl);
      End;
    CM_PROXY :
      OpenInput(DM_PROXY, 'Proxy HTTP', 'Proxy HTTP (h' + Chr(147) + 'te:port ; vide : connexion directe, ' +
                'HTTPS compris) :', PrfStr('BROWSER', 'PROXY'));
    CM_HELP :
      ShowMsg('Tapez une adresse (http:// ou https://) puis Entr' + Chr(130) + 'e. Liens : clic ; Pr' + Chr(130) +
              'c' + Chr(130) + 'dent / Suivant : Alt+fl' + Chr(138) + 'ches ; Actualiser : F5 ; Arr' + Chr(136) +
              'ter : ' + Chr(144) + 'chap ; d' + Chr(130) + 'filement : fl' + Chr(138) +
              'ches, Pg.pr' + Chr(130) + 'c., Pg.suiv., barre d''espacement. Formulaires : cliquez un champ ' +
              'pour y taper, Entr' + Chr(130) + 'e l''envoie ; listes : clic (suivant), Maj+clic (pr' + Chr(130) +
              'c' + Chr(130) + 'dent). Code source : Ctrl+U ; outils de d' + Chr(130) + 'veloppement : F12 ; ' +
              'menu de la page : bouton droit.', 'Navigateur Web - Aide', MB_OK Or MB_INFORMATION);
    CM_ABOUT :
      ShowMsg('Navigateur Web de Pasdows 95 : portage pour Windows 95 (USER32, GDI32, WININET) du navigateur ' +
              'd''OS/2-0 (HTML, feuilles de style, JavaScript, images GIF, PNG, JPEG et BMP, formulaires, ' +
              'signets, codes QR, outils de d' + Chr(130) + 'veloppement, HTTPS). Programme ' + Chr(130) +
              'crit en Pascal et compil' + Chr(130) + ' par WPC.', 'A propos du Navigateur Web',
              MB_OK Or MB_INFORMATION);
  End;
  UpdateButtons;
End;

Procedure ToolPress(K : LongInt);
Begin
  If Not BtnEnabled(K) Then Exit;
  Case K Of
    BT_BACK : Command(CM_BACK);
    BT_FWD : Command(CM_FORWARD);
    BT_STOP : Command(CM_STOP);
    BT_RELOAD : Command(CM_RELOAD);
    BT_HOME : Command(CM_HOME);
    BT_MARK : Command(CM_ADDMARK);
    BT_SRC : Command(CM_SOURCE);
  End;
End;

{ raccourcis du clavier (WM_KEYDOWN) ; vrai si traite }
Function MainKey(Vk : LongInt) : Boolean;
Var Ctl, Sh : Boolean;
Begin
  MainKey := True;
  Ctl := (GetKeyState(VK_CONTROL) And $8000) <> 0;
  Sh := (GetKeyState(VK_SHIFT) And $8000) <> 0;
  If Vk = VK_F5 Then Command(CM_RELOAD)
  Else If Vk = VK_ESCAPE Then Command(CM_STOP)
  Else If Vk = VK_F1 Then Command(CM_HELP)
  Else If Vk = VK_F12 Then Command(CM_DEVTOOLS)
  Else If (Vk = VK_F10) And Sh Then ShowContext(VW Div 2, VH Div 2)
  Else If Ctl And (Vk = Ord('U')) Then Command(CM_SOURCE)
  Else If Ctl And (Vk = Ord('L')) Then
  Begin
    Dummy := SetFocus(UrlEf);
    Dummy := SendMessageA(UrlEf, EM_SETSEL, 0, -1);
  End
  Else If Ctl And (Vk = Ord('D')) Then Command(CM_ADDMARK)
  Else If Ctl And (Vk = Ord('O')) Then Command(CM_OPENURL)
  Else If Ctl And (Vk = Ord('S')) Then Command(CM_SAVE)
  Else MainKey := False;
End;

{ Alt+fleches (WM_SYSKEYDOWN) }
Function MainSysKey(Vk : LongInt) : Boolean;
Begin
  MainSysKey := True;
  If Vk = VK_LEFT Then Command(CM_BACK)
  Else If Vk = VK_RIGHT Then Command(CM_FORWARD)
  Else If Vk = VK_F10 Then
  Begin
    If (GetKeyState(VK_SHIFT) And $8000) <> 0 Then ShowContext(VW Div 2, VH Div 2)
    Else MainSysKey := False;
  End
  Else MainSysKey := False;
End;

{ champ Adresse (EDIT sous-classe) : Entree charge l'adresse, Echap
  remet celle de la page et arrete le chargement }
Function UrlProc(H, Msg, WP, LP : LongInt) : LongInt; stdcall;
Begin
  UrlProc := 0;
  If Msg = WM_KEYDOWN Then
    Case WP Of
      VK_RETURN :
        Begin
          GoTyped;
          Exit;
        End;
      VK_ESCAPE :
        Begin
          Command(CM_STOP);
          SetUrlText(CurUrl);
          Exit;
        End;
      VK_F1, VK_F5, VK_F12 :
        Begin
          Dummy := Ord(MainKey(WP));
          Exit;
        End;
      { raccourcis Ctrl+lettre du navigateur (Ctrl+A, C, V, X : champ) }
      Ord('D'), Ord('L'), Ord('O'), Ord('S'), Ord('U') :
        If (GetKeyState(VK_CONTROL) And $8000) <> 0 Then
        Begin
          Dummy := Ord(MainKey(WP));
          Exit;
        End;
    End;
  If (Msg = WM_CHAR) And (WP In [4, 12, 15, 19, 21]) Then Exit;
  If (Msg = WM_SYSKEYDOWN) And MainSysKey(WP) Then Exit;
  If (Msg = WM_CHAR) And ((WP = 13) Or (WP = 27)) Then Exit;
  UrlProc := CallWindowProcA(UrlOldProc, H, Msg, WP, LP);
End;

Function MainProc(H, Msg, WP, LP : LongInt) : LongInt; stdcall;
Var K, Id : LongInt;
Begin
  MainProc := 0;
  Case Msg Of
    WM_SIZE :
      If View <> 0 Then
      Begin
        K := VW;
        LayoutChildren;
        If K <> VW Then Relayout Else UpdateScroll;
        Dummy := InvalidateRect(H, 0, 0);
      End;
    WM_PAINT : PaintClient(H);
    WM_ERASEBKGND : MainProc := 1;
    WM_TIMER : If WP = TIMER_ID Then TimerTick;
    WM_COMMAND :
      Begin
        Id := WP And $FFFF;
        If Id = ID_GO Then GoTyped
        { notifications des controles (champ Adresse, outils) : ignorees }
        Else If (LP = 0) Or (Id >= CM_OPENURL) Then Command(Id);
      End;
    WM_VSCROLL :
      Case WP And $FFFF Of
        SB_LINEUP : ScrollTo(ScrollY - 32);
        SB_LINEDOWN : ScrollTo(ScrollY + 32);
        SB_PAGEUP : ScrollTo(ScrollY - VH + 24);
        SB_PAGEDOWN : ScrollTo(ScrollY + VH - 24);
        SB_THUMBTRACK, SB_THUMBPOSITION : ScrollTo(((WP Shr 16) And $FFFF) * 16);
      End;
    WM_LBUTTONDOWN :
      Begin
        BtnDown := BtnAt(S16(LP), S16(LP Shr 16));
        BtnHover := BtnDown;
        If BtnDown >= 0 Then
        Begin
          Dummy := SetCapture(H);
          RedrawToolbar;
        End;
      End;
    WM_LBUTTONUP :
      Begin
        K := BtnAt(S16(LP), S16(LP Shr 16));
        If BtnDown >= 0 Then Dummy := ReleaseCapture;
        If (BtnDown >= 0) And (K = BtnDown) Then
        Begin
          BtnDown := -1;
          ToolPress(K);
        End;
        BtnDown := -1;
        RedrawToolbar;
      End;
    WM_MOUSEMOVE :
      Begin
        K := BtnAt(S16(LP), S16(LP Shr 16));
        If K <> BtnHover Then
        Begin
          BtnHover := K;
          If K >= 0 Then SetStatus(BtnHint(K));
          If BtnDown >= 0 Then RedrawToolbar;
        End;
      End;
    WM_KEYDOWN :
      If Not MainKey(WP) Then MainProc := DefWindowProcA(H, Msg, WP, LP);
    WM_SYSKEYDOWN :
      If Not MainSysKey(WP) Then MainProc := DefWindowProcA(H, Msg, WP, LP);
    WM_CLOSE :
      Begin
        StopLoading;
        CloseDlg;
        If QrWnd <> 0 Then Dummy := DestroyWindow(QrWnd);
        QrWnd := 0;
        Dummy := KillTimer(H, TIMER_ID);
        Dummy := DestroyWindow(H);
      End;
    WM_DESTROY : PostQuitMessage(0);
  Else
    MainProc := DefWindowProcA(H, Msg, WP, LP);
  End;
End;

{ --- barre de menus (USER32) --- }

Procedure MItem(M, Id : LongInt; S : String);
Begin
  If Id = 0 Then Dummy := AppendMenuA(M, MF_SEPARATOR, 0, 0)
  Else Dummy := AppendMenuA(M, MF_STRING, Id, Z(S));
End;

Procedure MPopup(Bar, Sub : LongInt; S : String);
Begin
  Dummy := AppendMenuA(Bar, MF_POPUP, Sub, Z(S));
End;

Procedure BuildMenu;
Var M : LongInt;
Begin
  MenuBar := CreateMenu;
  M := CreatePopupMenu;
  MItem(M, CM_OPENURL, '&Ouvrir une adresse...' + Chr(9) + 'Ctrl+O');
  MItem(M, CM_OPENFILE, 'Ouvrir un &fichier...');
  MItem(M, CM_SAVE, '&Enregistrer la page sous...' + Chr(9) + 'Ctrl+S');
  MItem(M, 0, '');
  MItem(M, CM_QUIT, '&Quitter');
  MPopup(MenuBar, M, '&Fichier');
  M := CreatePopupMenu;
  MenuView := M;
  MItem(M, CM_RELOAD, '&Actualiser' + Chr(9) + 'F5');
  MItem(M, CM_STOP, 'A&rr' + Chr(136) + 'ter' + Chr(9) + Chr(144) + 'chap');
  MItem(M, 0, '');
  MItem(M, CM_SOURCE, '&Source de la page' + Chr(9) + 'Ctrl+U');
  MItem(M, CM_IMAGES, '&Charger les images');
  MItem(M, 0, '');
  MItem(M, CM_QR, 'Code &QR de la page');
  MItem(M, CM_DEVTOOLS, '&Outils de d' + Chr(130) + 'veloppement' + Chr(9) + 'F12');
  MPopup(MenuBar, M, '&Affichage');
  M := CreatePopupMenu;
  MItem(M, CM_BACK, '&Pr' + Chr(130) + 'c' + Chr(130) + 'dent' + Chr(9) + 'Alt+Gauche');
  MItem(M, CM_FORWARD, '&Suivant' + Chr(9) + 'Alt+Droite');
  MItem(M, CM_HOME, 'Page d''&accueil');
  MItem(M, 0, '');
  MItem(M, CM_HIST0, '&Historique...');
  MPopup(MenuBar, M, 'A&ller');
  M := CreatePopupMenu;
  MItem(M, CM_ADDMARK, '&Ajouter cette page' + Chr(9) + 'Ctrl+D');
  MItem(M, CM_MARKS, '&G' + Chr(130) + 'rer les signets...');
  MPopup(MenuBar, M, '&Signets');
  M := CreatePopupMenu;
  MItem(M, CM_SETHOME, '&D' + Chr(130) + 'finir comme page d''accueil');
  MItem(M, CM_PROXY, '&Proxy...');
  MPopup(MenuBar, M, '&Options');
  M := CreatePopupMenu;
  MItem(M, CM_HELP, '&Utilisation' + Chr(9) + 'F1');
  MItem(M, 0, '');
  MItem(M, CM_ABOUT, '&A propos du Navigateur Web');
  MPopup(MenuBar, M, '&?');
  Dummy := SetMenu(MainWnd, MenuBar);
End;

{ --- menu contextuel de la page (bouton droit, Maj+F10) --- }

Procedure MItemA(M, Id : LongInt; Dis : Boolean; S : String);
Begin
  If Dis Then Dummy := AppendMenuA(M, MF_STRING Or MF_GRAYED, Id, Z(S))
  Else Dummy := AppendMenuA(M, MF_STRING, Id, Z(S));
End;

Procedure ShowContext(X, Y : LongInt);
Var M, Cmd : LongInt; O : POp; Src : Boolean; P : Array[0..1] Of LongInt;
Begin
  O := HitOp(X, Y);
  CtxLink := '';
  CtxElem := Nil;
  If O <> Nil Then CtxElem := O^.Elem;
  If (O <> Nil) And (O^.Link <> 0) Then CtxLink := LinkUrl(O^.Link);
  If StartsWith(CtxLink, 'javascript:') Or StartsWith(CtxLink, 'mailto:') Then CtxLink := '';
  Src := StartsWith(CurUrl, 'view-source:');
  M := CreatePopupMenu;
  If M = 0 Then Exit;
  If CtxLink <> '' Then
  Begin
    MItemA(M, CM_OPENLINK, False, 'Ouvrir le &lien');
    MItemA(M, CM_QRLINK, False, 'Code QR du l&ien');
    MItemA(M, CM_COPYLINK, False, 'Copier l''&adresse du lien');
    MItem(M, 0, '');
  End;
  MItemA(M, CM_BACK, HistPos <= 0, '&Pr' + Chr(130) + 'c' + Chr(130) + 'dent' + Chr(9) + 'Alt+Gauche');
  MItemA(M, CM_FORWARD, HistPos >= HistLen - 1, '&Suivant' + Chr(9) + 'Alt+Droite');
  MItemA(M, CM_RELOAD, CurUrl = '', '&Actualiser' + Chr(9) + 'F5');
  MItem(M, 0, '');
  If Src Then MItemA(M, CM_SOURCE, False, 'Voir la &page' + Chr(9) + 'Ctrl+U')
  Else MItemA(M, CM_SOURCE, CurUrl = '', 'Voir le &code source' + Chr(9) + 'Ctrl+U');
  MItem(M, 0, '');
  MItemA(M, CM_SAVE, RawLen + SrcLen = 0, '&Enregistrer sous...');
  MItemA(M, CM_QR, CurUrl = '', 'Cr' + Chr(130) + 'er un code &QR pour cette page');
  MItem(M, 0, '');
  MItemA(M, CM_INSPECT, False, '&Inspecter' + Chr(9) + 'F12');
  P[0] := X; P[1] := Y;
  Dummy := ClientToScreen(View, LongInt(@P));
  Cmd := TrackPopupMenu(M, TPM_RETURNCMD, P[0], P[1], 0, MainWnd, 0);
  Dummy := DestroyMenu(M);
  If Cmd > 0 Then Command(Cmd);
End;

{ classe de fenetre }
Procedure RegClass(Name : String; Proc, Style, Cur : LongInt);
Var C : TWndCls;
Begin
  PutZ(LongInt(@NameZ3), Name);
  C.Style := Style; C.Proc := Proc; C.ClsExtra := 0; C.WndExtra := 0;
  C.Inst := Inst; C.Icon := 0; C.Cursor := Cur; C.Brush := 0;
  C.MenuName := 0; C.ClassName := LongInt(@NameZ3);
  Dummy := RegisterClassA(LongInt(@C));
End;

{ controle enfant de la fenetre principale }
Function MainCtl(Cls, Txt : String; Style, Id : LongInt) : LongInt;
Begin
  PutZ(LongInt(@NameZ3), Cls);
  MainCtl := CreateWindowExA(0, LongInt(@NameZ3), Z(Txt), WS_CHILD Or WS_VISIBLE Or Style, 0, 0, 100, 22,
                             MainWnd, Id, Inst, 0);
End;

Var
  Sw, Sh, Ww, Wh, K : LongInt;
  StartUrl : String;

BEGIN
  FpuQuiet;
  StackInit;
  TraceOn := 0;
  Inst := GetModuleHandleA(0);
  MainWnd := 0;
  ArenaInit; LaInit;
  SrcBuf := MemAlloc(SRC_MAX + 16);
  ImgBuf := MemAlloc(SRC_MAX + 16);
  RawBuf := MemAlloc(SRC_MAX + 16); RawLen := 0;
  QrWnd := 0; CtxLink := '';
  JsStk := 0; JsSp := 0; JsConN := 0; JsConFirst := 0; JsRand := 0; NetN := 0; LoadingRes := 0; HoverElem := Nil;
  JsPendingOnload := False;
  JsStk := MemAlloc(JS_STKMAX * SizeOf(TJV) + 16);
  SrcLen := 0; ImgLen := 0;
  FBusy := 0; FDone := 0; FAbort := 0; NetReady := 0; InetH := 0; InetPx := '';
  Root := Nil; OpFirst := Nil; OpLast := Nil; PageH := 0; ScrollY := 0; LayGen := 0;
  PageBg := $FFFFFF; PageFg := 0; LinkFg := $0000EE;
  HistPos := 0; HistLen := 0; HistMove := 0;
  Pending := 0; LoadingPage := 0; LoadingImg := 0; TimerOn := 0; NeedLayout := 0; RefreshTick := 0; SigN := -1;
  BtnDown := -1; BtnHover := -1; StatusText := ''; LinkHover := ''; CurUrl := '';
  DlgWnd := 0; DlgEf := 0; DlgLb := 0; MenuBar := 0; MenuView := 0; View := 0;
  NImgs := 0; NCtls := 0; NForms := 0; FocusCtl := -1; ViewSource := False; Plain := False; PlainText := False;
  SrcMode := False; Busy := False; CurPen := 0; CurPenC := -1;
  LoadImages := PrfStr('BROWSER', 'IMAGES') <> '0';
  ProxyLoad;
  If (SrcBuf = 0) Or (ImgBuf = 0) Or (ArBase = 0) Or (LaBase = 0) Then
  Begin
    Dummy := MessageBoxA(0, Z('M' + Chr(130) + 'moire insuffisante pour le Navigateur Web.'), Z2('Navigateur Web'),
                         MB_OK Or MB_ERROR);
    ExitProcess(1);
  End;
  { polices : 8x16, 12x24 et 16x32 (tailles du moteur de mise en page) }
  For K := 1 To 3 Do
  Begin
    PutZ(LongInt(@NameZ3), 'Fixedsys');
    Fonts[K] := CreateFontA(CharHs[K], CharWs[K], 0, 0, 400, 0, 0, 0, 0, 0, 0, 0, 1, LongInt(@NameZ3));
  End;
  CurArrow := LoadCursorA(0, IDC_ARROW);
  CurWait := LoadCursorA(0, IDC_WAIT);
  { icones de la barre d'outils : BITMAPINFOHEADER (40 octets) }
  For K := 0 To 9 Do IconBmi[K] := 0;
  IconBmi[0] := 40; IconBmi[1] := 32; IconBmi[2] := 32; IconBmi[3] := 1 Or (24 Shl 16);
  For K := 0 To NBTN - 1 Do MakeIcon(K, FACE);
  MakeIcon(NBTN, 0);
  RegClass('PasdowsBrowser', LongInt(@MainProc), CS_DBLCLKS, CurArrow);
  RegClass('PasdowsBrowserView', LongInt(@ViewProc), CS_DBLCLKS, 0);
  RegClass('PasdowsBrowserDlg', LongInt(@DlgProc), 0, CurArrow);
  RegClass('PasdowsBrowserQr', LongInt(@QrProc), 0, CurArrow);
  RegClass('PasdowsBrowserDev', LongInt(@DevProc), CS_DBLCLKS, CurArrow);
  DevOpen := False; DevPick := False; DevWin := 0; DevIn := 0; DevSb := 0; DevH := 0; DevTab := DT_INSP;
  DevSel := Nil; DevColN := 0; DevSrcSel := 0; DevScrSel := 0; DevEditLine := -1; DevHistN := 0; DevHistPos := 0;
  DevNetSel := -1; CtxElem := Nil; B2Down := False;
  For K := 1 To 5 Do DevTop[K] := 0;
  Sw := GetSystemMetrics(SM_CXSCREEN); Sh := GetSystemMetrics(SM_CYSCREEN);
  Ww := MinI(Sw, 760); Wh := MinI(Sh - 40, 560);
  PutZ(LongInt(@NameZ3), 'PasdowsBrowser');
  MainWnd := CreateWindowExA(0, LongInt(@NameZ3), Z('Navigateur Web de Pasdows 95'),
                             WS_OVERLAPPEDWINDOW Or WS_CLIPCHILDREN,
                             MaxI(0, (Sw - Ww) Div 2), MaxI(0, (Sh - 28 - Wh) Div 2), Ww, Wh, 0, 0, Inst, 0);
  If MainWnd = 0 Then ExitProcess(1);
  BuildMenu;
  CheckItem(CM_IMAGES, LoadImages);
  UrlEf := MainCtl('EDIT', '', WS_BORDER Or WS_TABSTOP Or ES_AUTOHSCROLL, ID_URL);
  Dummy := SendMessageA(UrlEf, EM_LIMITTEXT, 250, 0);
  UrlOldProc := SetWindowLongA(UrlEf, GWL_WNDPROC, LongInt(@UrlProc));
  GoBtn := MainCtl('BUTTON', 'Aller', WS_TABSTOP Or BS_PUSHBUTTON, ID_GO);
  View := MainCtl('PasdowsBrowserView', '', 0, ID_VIEW);
  VScroll := MainCtl('SCROLLBAR', '', SBS_VERT, ID_VSCROLL);
  LayoutChildren;
  Dummy := ShowWindow(MainWnd, 1);
  Dummy := UpdateWindow(MainWnd);
  StartUrl := '';
  If ParamCount > 0 Then StartUrl := ParamStr(1);
  If StartUrl = '' Then StartUrl := HomeUrl;
  Navigate(StartUrl, '', True);
  { page d'accueil : on tape d'abord une adresse ; sinon la page a le focus }
  If ParamCount > 0 Then Dummy := SetFocus(View)
  Else
  Begin
    Dummy := SetFocus(UrlEf);
    Dummy := SendMessageA(UrlEf, EM_SETSEL, 0, -1);
  End;
  While GetMessageA(LongInt(@Qmsg), 0, 0, 0) > 0 Do
  Begin
    Dummy := TranslateMessage(LongInt(@Qmsg));
    Dummy := DispatchMessageA(LongInt(@Qmsg));
  End;
  ExitProcess(0);
END.
