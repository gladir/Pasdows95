{ @author: Sylvain Maltais (support@gladir.com)
  @created: 2026 (OS2-0), 2026 (Pasdows 95)
  @website(https://www.gladir.com/pasdows95)
  @abstract(Target: WPC -CW32)
  @description: MANETTE - Manette de jeu : essai et informations sur les
                manettes USB (Xbox 360, Xbox One/Series, HID) branchees,
                par le pilote GAMEPAD.DLL de Pasdows 95 (Demarrer,
                Parametres), ou par XInput et le pilote de jeu de Windows.
}

{ MANETTE [/TEST]

  Compilation : WPC -CW32 APPS\MANETTE.PAS MANETTE.EXE   (Pasdows 95)

  Portage pour Windows 95 de l'application du Presentation Manager
  MANETTE.PAS du projet OS2-0 : le code est inchange ; les fonctions de
  PM qu'il appelle sont reecrites sur USER32, GDI32 et KERNEL32 (couche
  PM -> Win32 plus bas, avec deux fenetres : la principale et la boite
  des vibrations, et ses boutons) ; GAMEPAD est donne par la couche des
  manettes : sous Pasdows 95, GAMEPAD.DLL, la pile USB d'OS2-0 (UHCI,
  OHCI, EHCI, xHCI ; manettes Xbox 360, Xbox One/Series et HID), commune
  a tous les programmes ; sous Windows (95 a 11), XInput et le pilote de
  jeu (WINMM), sans controleurs ni ports USB a montrer. Le meme
  MANETTE.EXE tourne dans Pasdows 95 et sous Windows.

  Ajouts de Pasdows 95 : menu Manette -> Prendre les controleurs tenus
  par le BIOS (HKLM\Software\Pasdows\Manette, PrendreBIOS) : par defaut
  GAMEPAD.DLL laisse au BIOS les controleurs USB qu'il garde (clavier et
  souris USB du BIOS) ; coche, il les prend aussi. Le rapport va dans
  C:\MANETTE.TXT sous Pasdows, dans le dossier de l'utilisateur sous
  Windows. MANETTE /TEST ecrit par OutputDebugStringA (journal COM1 du
  noyau sous Pasdows 95).

  Manette de jeu sert a essayer la manette en service et a savoir ce
  qu'elle est. La fenetre (Presentation Manager, apparence d'OS/2 Warp 3)
  a trois vues, choisies par les onglets du haut ou par le menu Affichage :

  - Test : une manette dessinee dont les boutons s'allument quand on les
    presse (A, B, X, Y, LB, RB, View, Menu, Xbox, Partager, clics des
    sticks, croix), les deux sticks en cercle avec un point qui bouge et
    leurs valeurs (-32768 a 32767), les gachettes en barres (0 a 255), la
    croix en angle (hat), les 32 boutons du masque, le nombre de rapports
    recus et leur debit par seconde ;
  - Informations : VID/PID, fabricant, produit, numero de serie,
    protocole, vitesse USB, controleur hote et port, points d'acces,
    intervalle, nombre de boutons et d'axes, vibreur, erreurs, puis la
    liste des controleurs USB (GpHostCount, GpHostInfo) et de leurs ports
    racine (GpPortInfo) ;
  - Donnees brutes : le dernier rapport recu en hexadecimal (GpRaw) et
    les descripteurs USB (GpDesc) en hexadecimal avec un court decodage
    (appareil, configuration, interface, point d'acces, HID).

  Les boutons 1 a 4 en haut a droite (ou le menu Manette, ou les touches
  1 a 4) choisissent la manette ; un voyant vert indique celles qui sont
  branchees. Manette -> Vibrations... ouvre une boite de dialogue avec un
  curseur par moteur (gauche : gros moteur, droit : petit) et le bouton
  Tester les vibrations, qui joue un court motif.

  Pilote : GAMEPAD.DLL (DLL/GAMEPAD.PAS) est chargee a la demande par
  DosLoadModule et ses fonctions sont cherchees par leur nom
  (DosQueryProcAddr) : sans la DLL, le programme demarre quand meme et
  explique ce qui manque. Le pilote est scrute (pas d'interruption) :
  une minuterie de 30 ms appelle GpPoll pour chacune des 4 manettes
  (Affichage -> Actualisation automatique ; F5 relit tout).

  Dessin : toute la zone cliente est dessinee dans une image en memoire
  de 632 x 420 points (16 couleurs du VGA, police 8 x 16 lue par
  VioGetFont) ; seule la partie qui a change depuis l'image precedente
  est recopiee par GpiDrawBits. Les minuteries de la fenetre sont
  arretees tant qu'une boite de message ou de dialogue est ouverte (la
  boite des vibrations a sa propre minuterie, qui continue de servir le
  pilote).

  Fichier -> Enregistrer le rapport ecrit tout (manettes, etats, rapports
  bruts, descripteurs, controleurs et ports) dans C:\MANETTE.TXT.

  MANETTE /TEST ecrit les informations, quelques etats lus et la duree du
  dessin d'une image sur COM1, sans ouvrir de fenetre (essais
  automatiques) ; MANETTE /TEST /CON les ecrit sur la sortie standard a
  la place (lance depuis la console serie, la sortie standard va deja sur
  COM1 : ecrire aux deux endroits doublerait chaque ligne). }

Program Manette;

{$APPTYPE GUI}

{$R-,S-,I-}

Type
  TBytes = Array[0..$3FFFFFFF] Of Byte;
  PBytes = ^TBytes;
  TLongs = Array[0..$0FFFFFFF] Of LongInt;
  PLongs = ^TLongs;
  PLong = ^LongInt;

Const
  { zone cliente et image en memoire }
  CW = 632; CH = 420;
  BW = 632; BH = 420;
  TopH = 26;                       { barre des onglets et des manettes }
  BodyY1 = 28; BodyY2 = 397;       { corps de la vue }
  StatY = 400;                     { barre d'etat }
  TxtRows = 22;                    { lignes visibles des vues de texte }
  TxtY0 = 33;
  MaxLines = 600;

  WM_PAINT = $0023; WM_COMMAND = $0020; WM_TIMER = $0024; WM_CLOSE = $0029; WM_QUIT = $002A;
  WM_CONTROL = $0030; WM_CHAR = $007A; WM_ERASEBACKGROUND = $004F;
  WM_MOUSEMOVE = $0070; WM_BUTTON1DOWN = $0071; WM_BUTTON1UP = $0072; WM_BUTTON1DBLCLK = $0073;
  FCF_TITLEBAR = 1; FCF_SYSMENU = 2; FCF_MINBUTTON = $10; FCF_DLGBORDER = $100; FCF_TASKLIST = $800;
  HWND_DESKTOP = 1; HWND_TOP = 3;
  SWP_SIZE = 1; SWP_MOVE = 2; SWP_ZORDER = 4; SWP_SHOW = 8; SWP_ACTIVATE = $80;
  MIS_TEXT = 1; MIS_SUBMENU = $10; MIS_SEPARATOR = 4;
  MM_SETITEMATTR = $0192; MIA_CHECKED = $2000; MIA_DISABLED = $4000;
  SV_CXSCREEN = 20; SV_CYSCREEN = 21;
  MB_OK = 0; MB_OKCANCEL = 1; MB_QUERY = $10; MB_ICONEXCLAMATION = $20; MB_ICONINFO = $30;
  MB_MOVEABLE = $4000; MBID_OK = 1;
  KC_CHAR = 1; KC_VIRTUALKEY = 2; KC_SHIFT = 8; KC_CTRL = $10; KC_ALT = $20; KC_KEYUP = $40;
  VK_TAB = $06; VK_BACKTAB = $07; VK_NEWLINE = $08; VK_ESC = $0F; VK_SPACE = $10;
  VK_PAGEUP = $11; VK_PAGEDOWN = $12; VK_END = $13; VK_HOME = $14;
  VK_LEFT = $15; VK_UP = $16; VK_RIGHT = $17; VK_DOWN = $18; VK_ENTER = $1E;
  VK_F1 = $20; VK_F3 = $22; VK_F5 = $24;
  WC_BUTTON = $FFFF0003;
  WS_VISIBLE = $80000000; WS_TABSTOP = $00020000; WS_GROUP = $00010000;
  BS_PUSHBUTTON = 0; BS_DEFAULT = $0400; BN_CLICKED = 1;

  { commandes }
  cmSave = 100; cmQuit = 101;
  cmScan = 110; cmPad0 = 111; cmVib = 115; cmBios = 116;
  cmView0 = 120; cmAuto = 123;
  cmHelp = 130; cmBtnHelp = 131; cmAbout = 132;

  { boite des vibrations }
  ID_VTEST = 201; ID_VSTOP = 202; ID_VCLOSE = 203;
  VDW = 380; VDH = 214;

  { minuteries }
  TM_POLL = 1; TM_VIB = 2;
  PollMs = 30;

  { couleurs : les 16 du VGA (indices de la palette de l'image) }
  cBlack = 0; cDBlue = 1; cDGreen = 2; cDCyan = 3; cDRed = 4; cDMag = 5; cBrown = 6; cGray = 7;
  cDGray = 8; cBlue = 9; cGreen = 10; cCyan = 11; cRed = 12; cMag = 13; cYellow = 14; cWhite = 15;
  VgaRgb : Array[0..15] Of LongInt = (
    $000000, $000080, $008000, $008080, $800000, $800080, $808000, $C0C0C0,
    $808080, $0000FF, $00FF00, $00FFFF, $FF0000, $FF00FF, $FFFF00, $FFFFFF);

  { couleurs RVB pour le dessin GPI de la boite des vibrations }
  rGris = $C0C0C0; rBlanc = $FFFFFF; rNoir = $000000; rOmbre = $808080; rBleu = $000080;
  rCyan = $008080; rRouge = $800000;

  { noms des 32 boutons du masque (cases de la vue Test) }
  BtnName : Array[0..15] Of String[4] = (
    'A', 'B', 'X', 'Y', 'LB', 'RB', 'View', 'Menu', 'LS', 'RS', 'Xbox', 'Haut', 'Bas', 'Gch', 'Drt', 'Part');
  BtnLong : Array[0..15] Of String[24] = (
    'A', 'B', 'X', 'Y', 'LB ('#130'paule gauche)', 'RB ('#130'paule droite)',
    'View / Back', 'Menu / Start', 'LS (clic stick gauche)', 'RS (clic stick droit)',
    'Guide (bouton Xbox)', 'Croix : haut', 'Croix : bas', 'Croix : gauche', 'Croix : droite',
    'Share / Partager');
  HatName : Array[0..7] Of String[12] = (
    'haut', 'haut-droite', 'droite', 'bas-droite', 'bas', 'bas-gauche', 'gauche', 'haut-gauche');
  HatDX : Array[0..7] Of LongInt = (0, 21, 30, 21, 0, -21, -30, -21);
  HatDY : Array[0..7] Of LongInt = (-30, -21, 0, 21, 30, 21, 0, -21);
  ViewName : Array[0..2] Of String[16] = ('Test', 'Informations', 'Donn'#130'es brutes');

  { motif de Tester les vibrations : gauche, droit, duree en ms }
  PatN = 9;
  PatL : Array[0..8] Of LongInt = (255, 0, 0, 0, 128, 0, 255, 255, 0);
  PatR : Array[0..8] Of LongInt = (0, 0, 255, 0, 0, 128, 255, 0, 0);
  PatT : Array[0..8] Of LongInt = (400, 150, 400, 150, 300, 300, 500, 100, 0);

{ ==================================================================== }
{ Couche PM -> Win32 : les fonctions du Presentation Manager utilisees  }
{ par le jeu, reecrites sur USER32, GDI32 et KERNEL32                   }
{ ==================================================================== }
{ Le code du jeu est celui d'OS2-0, inchange : il appelle WinXxx, GpiXxx,
  DosGetDateTime, VioGetFont et KbdGetStatus comme sous OS/2. Ici :

  - fenetres : le cadre (Frame) et la zone client (Client) sont la meme
    fenetre de Windows ; une table relie chaque fenetre a la procedure de
    PM de sa classe (WinRegisterClass) ; PmwProc traduit les
    messages de Windows en messages de PM (WM_PAINT 23h, WM_CHAR 7Ah,
    WM_BUTTON1DOWN 71h, WM_TIMER 24h, WM_COMMAND 20h...) pour la
    procedure du jeu (MainProc) ; ce que le jeu laisse a WinDefWindowProc
    revient a DefWindowProcA (Alt+F4, F10, lettres soulignees des menus) ;
  - clavier : WM_KEYDOWN des touches sans caractere (fleches, F1 a F12...)
    et WM_CHAR deviennent WM_CHAR de PM (KC_VIRTUALKEY, KC_CHAR,
    KC_SCANCODE, KC_SHIFT, KC_CTRL, KC_ALT, KC_KEYUP, codes VK_ de PM) ;
  - coordonnees : origine de PM en bas a gauche, convertie avec la
    hauteur de la zone client de la fenetre ; rectangles de PM (bords
    droit et haut exclus) ; boutons (WinCreateWindow WC_BUTTON) : boutons
    de Windows, replaces depuis le bas quand le cadre change de taille,
    qui envoient WM_COMMAND (CMDSRC_PUSHBUTTON) ;
  - couleurs CLR_ : la palette VGA du PM d'OS2-0 (CLR_BLUE 5555FFh...),
    valeurs RVB au-dela de 15 ;
  - menus : le gabarit en memoire de WinCreateMenu (MENUTEMPLATE) devient
    une barre de menus (CreateMenu, AppendMenuA), ~ devient & ;
    MM_SETITEMATTR coche ou grise un article ;
  - GpiBox, GpiLine, GpiMove, GpiSetColor : RoundRect, Rectangle,
    MoveToEx, LineTo ; WinDrawText : police OEM 8 x 16 (Terminal), comme
    l'ecran de PM ; GpiDrawBits : StretchDIBits (en-tete BITMAPINFO2
    converti en BITMAPINFOHEADER) ;
  - VioGetFont : police 8 x 16 dessinee une fois par GDI (police OEM) et
    relue point par point ;
  - KbdGetStatus : etat des touches Maj, Ctrl et Alt (gauche et droite) ;
  - textes en page 437 ; titre, menus et boites de message convertis en
    ANSI sous Windows (passes tels quels sous Pasdows 95, qui affiche les
    programmes de WPC avec la police de l'ecran). }

Type
  PmwPB = ^Byte;
  PmwPL = ^LongInt;

Var
  PmwDummy, PmwInst, PmwWnd, PmwMenu, PmwCH, PmwStyle, PmwOem : LongInt;
  PmwCurX, PmwCurY, PmwClr, PmwFontH, PmwNullBr : LongInt;
  PmwDef, PmwInPaint : Boolean;
  PmwPmMsg : LongInt;
  PmwMsg : Array[0..7] Of LongInt;
  PmwPs : Array[0..15] Of LongInt;
  PmwZ, PmwZ2 : Array[0..1023] Of Byte;
  PmwBmi : Array[0..40 + 1024 - 1] Of Byte;
  PmwFont : Array[0..4095] Of Byte;
  PmwFontOk : Boolean;
  { police : decalage vertical dans la cellule de 8 x 16 et hauteur au-dessus
    de la ligne de base (Pasdows : 8 x 16, 0 et 12) }
  PmwFontDy, PmwFontAsc : LongInt;
  PmwPenC, PmwPenH, PmwBrC, PmwBrH : Array[0..15] Of LongInt;
  PmwPenN, PmwBrN : LongInt;
  PmwOA : Array[0..255] Of Byte;
  PmwOAOk : Boolean;
  PmwWav : Array[0..1, 0..65536 + 44 - 1] Of Byte;
  PmwWavN : LongInt;
  { fenetres et leur procedure de PM ; classes ; boutons (coordonnees de
    PM, depuis le bas de la fenetre mere) }
  PmwHw, PmwHp : Array[0..15] Of LongInt;
  PmwHn, PmwNewP, PmwCurH, PmwPaintH, PmwRgbMode : LongInt;
  PmwClN : Array[0..7] Of String[40];
  PmwClP : Array[0..7] Of LongInt;
  PmwClCnt : LongInt;
  PmwKid, PmwKidPar, PmwKidX, PmwKidY, PmwKidW, PmwKidH : Array[0..15] Of LongInt;
  PmwKidN : LongInt;

Function XwGetModuleHandleA(P : LongInt) : LongInt; stdcall;
  external 'kernel32.dll' name 'GetModuleHandleA';
Procedure XwGetLocalTime(P : LongInt); stdcall;
  external 'kernel32.dll' name 'GetLocalTime';
Function XwRegOpenKeyExA(K, Sub, Opt, Sam, PRes : LongInt) : LongInt; stdcall;
  external 'advapi32.dll' name 'RegOpenKeyExA';
Function XwRegQueryValueExA(K, Name, Res, PTyp, Data, PLen : LongInt) : LongInt; stdcall;
  external 'advapi32.dll' name 'RegQueryValueExA';
Function XwRegCloseKey(K : LongInt) : LongInt; stdcall;
  external 'advapi32.dll' name 'RegCloseKey';
Function XwRegisterClassA(P : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'RegisterClassA';
Function XwCreateWindowExA(Ex, Cls, Title, Style, X, Y, W, H, Par, Menu, Inst, Param : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'CreateWindowExA';
Function XwDestroyWindow(H : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'DestroyWindow';
Function XwShowWindow(H, N : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'ShowWindow';
Function XwSetWindowPos(H, A, X, Y, W, Hh, F : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'SetWindowPos';
Function XwGetWindowRect(H, P : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'GetWindowRect';
Function XwDefWindowProcA(H, Msg, WP, LP : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'DefWindowProcA';
Function XwGetMessageA(P, H, F, L : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'GetMessageA';
Function XwTranslateMessage(P : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'TranslateMessage';
Function XwDispatchMessageA(P : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'DispatchMessageA';
Procedure XwPostQuitMessage(Code : LongInt); stdcall;
  external 'user32.dll' name 'PostQuitMessage';
Function XwPostMessageA(H, Msg, WP, LP : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'PostMessageA';
Function XwSendMessageA(H, Msg, WP, LP : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'SendMessageA';
Function XwBeginPaint(H, P : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'BeginPaint';
Function XwEndPaint(H, P : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'EndPaint';
Function XwGetDC(H : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'GetDC';
Function XwReleaseDC(H, Dc : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'ReleaseDC';
Function XwInvalidateRect(H, P, Erase : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'InvalidateRect';
Function XwGetClientRect(H, P : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'GetClientRect';
Function XwAdjustWindowRectEx(P, Style, Menu, Ex : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'AdjustWindowRectEx';
Function XwSetFocus(H : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'SetFocus';
Function XwGetActiveWindow : LongInt; stdcall;
  external 'user32.dll' name 'GetActiveWindow';
Function XwEnableWindow(H, E : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'EnableWindow';
Function XwSetActiveWindow(H : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'SetActiveWindow';
Function XwGetWindowLongA(H, I : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'GetWindowLongA';
Function XwGetMenu(H : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'GetMenu';
Procedure XwSleep(Ms : LongInt); stdcall;
  external 'kernel32.dll' name 'Sleep';
Function XwTickCount : LongInt; stdcall;
  external 'kernel32.dll' name 'GetTickCount';
Function XwSetForegroundWindow(H : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'SetForegroundWindow';
Function XwSetTimer(H, Id, Ms, Proc : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'SetTimer';
Function XwKillTimer(H, Id : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'KillTimer';
Function XwMessageBoxA(H, Text, Cap, Typ : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'MessageBoxA';
Function XwMessageBeep(T : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'MessageBeep';
Function XwCreateMenu : LongInt; stdcall;
  external 'user32.dll' name 'CreateMenu';
Function XwCreatePopupMenu : LongInt; stdcall;
  external 'user32.dll' name 'CreatePopupMenu';
Function XwAppendMenuA(M, Flags, Id, Text : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'AppendMenuA';
Function XwSetMenu(H, M : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'SetMenu';
Function XwDrawMenuBar(H : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'DrawMenuBar';
Function XwCheckMenuItem(M, Id, Flags : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'CheckMenuItem';
Function XwEnableMenuItem(M, Id, Flags : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'EnableMenuItem';
Function XwGetSystemMetrics(I : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'GetSystemMetrics';
Function XwLoadCursorA(I, N : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'LoadCursorA';
Function XwGetKeyState(K : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'GetKeyState';
Function XwSetWindowTextA(H, P : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'SetWindowTextA';
Function XwSetCapture(H : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'SetCapture';
Function XwReleaseCapture : LongInt; stdcall;
  external 'user32.dll' name 'ReleaseCapture';
Function XwGetFocus : LongInt; stdcall;
  external 'user32.dll' name 'GetFocus';
Function XwGetEnvironmentVariableA(Name, Buf, N : LongInt) : LongInt; stdcall;
  external 'kernel32.dll' name 'GetEnvironmentVariableA';
Function XwFillRect(Dc, P, Br : LongInt) : LongInt; stdcall;
  external 'user32.dll' name 'FillRect';
Function XwCreateCompatibleDC(Dc : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'CreateCompatibleDC';
Function XwCreateCompatibleBitmap(Dc, W, H : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'CreateCompatibleBitmap';
Function XwDeleteDC(Dc : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'DeleteDC';
Function XwDeleteObject(H : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'DeleteObject';
Function XwCreateSolidBrush(C : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'CreateSolidBrush';
Function XwCreatePen(Style, W, C : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'CreatePen';
Function XwGetStockObject(I : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'GetStockObject';
Function XwCreateFontA(H, W, Esc, Ori, Wt, It, Un, St, Cs, Op, Cp, Q, Pf, Face : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'CreateFontA';
Function XwSelectObject(Dc, Obj : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'SelectObject';
Function XwTextOutA(Dc, X, Y, P, N : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'TextOutA';
Function XwSetTextColor(Dc, C : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'SetTextColor';
Function XwSetBkColor(Dc, C : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'SetBkColor';
Function XwSetBkMode(Dc, M : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'SetBkMode';
Function XwRoundRect(Dc, L, T, R, B, W, H : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'RoundRect';
Function XwRectangle(Dc, L, T, R, B : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'Rectangle';
Function XwMoveToEx(Dc, X, Y, P : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'MoveToEx';
Function XwLineTo(Dc, X, Y : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'LineTo';
Function XwSetPixel(Dc, X, Y, C : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'SetPixel';
Function XwGetTextMetricsA(Dc, P : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'GetTextMetricsA';
Function XwGetBkMode(Dc : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'GetBkMode';
Function XwExtTextOutA(Dc, X, Y, Opt, PR, P, N, PDx : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'ExtTextOutA';
Function XwPatBlt(Dc, X, Y, W, H, Rop : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'PatBlt';
Function XwGetPixel(Dc, X, Y : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'GetPixel';
Function XwPlaySoundA(S, M, F : LongInt) : LongInt; stdcall;
  external 'winmm.dll' name 'PlaySoundA';
Function XwStretchDIBits(Dc, X, Y, W, H, SX, SY, SW, SH, Bits, Bmi, Usage, Rop : LongInt) : LongInt; stdcall;
  external 'gdi32.dll' name 'StretchDIBits';

Function MainProc(H, Msg, Mp1, Mp2 : LongInt) : LongInt; Forward;
Function VibProc(H, Msg, Mp1, Mp2 : LongInt) : LongInt; Forward;
{ appel de la procedure de PM F (adresse donnee a WinRegisterClass) }
Function PmwDispatch(F, H, M, Mp1, Mp2 : LongInt) : LongInt;
Begin
  If F = LongInt(@VibProc) Then
  Begin
    PmwDispatch := VibProc(H, M, Mp1, Mp2);
    Exit;
  End;
  PmwDispatch := MainProc(H, M, Mp1, Mp2);
End;

{ procedure de PM de la fenetre H (la fenetre en creation prend celle de
  sa classe) }
Function PmwProcOf(H : LongInt) : LongInt;
Var I : LongInt;
Begin
  PmwProcOf := 0;
  For I := 0 To PmwHn - 1 Do
    If PmwHw[I] = H Then Begin PmwProcOf := PmwHp[I]; Exit; End;
  If (PmwNewP <> 0) And (PmwHn < 16) Then
  Begin
    PmwHw[PmwHn] := H; PmwHp[PmwHn] := PmwNewP; Inc(PmwHn);
    PmwProcOf := PmwNewP;
  End;
End;

{ hauteur de la zone client de H }
Function PmwHeight(H : LongInt) : LongInt;
Var R : Array[0..3] Of LongInt;
Begin
  R[3] := 0;
  If H <> 0 Then PmwDummy := XwGetClientRect(H, LongInt(@R));
  PmwHeight := R[3];
End;

{ boutons de H replaces depuis le bas (coordonnees de PM) }
Procedure PmwPlaceKids(H : LongInt);
Var I, Ch : LongInt;
Begin
  Ch := PmwHeight(H);
  For I := 0 To PmwKidN - 1 Do
    If PmwKidPar[I] = H Then
      PmwDummy := XwSetWindowPos(PmwKid[I], 0, PmwKidX[I], Ch - PmwKidY[I] - PmwKidH[I],
                                 PmwKidW[I], PmwKidH[I], $14);
End;

Function PmwRdB(A : LongInt) : LongInt;
Var Q : PmwPB;
Begin
  Q := Pointer(A);
  PmwRdB := Q^;
End;

Function PmwRdW(A : LongInt) : LongInt;
Begin
  PmwRdW := PmwRdB(A) Or (PmwRdB(A + 1) Shl 8);
End;

Function PmwRdL(A : LongInt) : LongInt;
Var Q : PmwPL;
Begin
  Q := Pointer(A);
  PmwRdL := Q^;
End;

Procedure PmwWrB(A, V : LongInt);
Var Q : PmwPB;
Begin
  Q := Pointer(A);
  Q^ := V And 255;
End;

Procedure PmwWrW(A, V : LongInt);
Begin
  PmwWrB(A, V); PmwWrB(A + 1, V Shr 8);
End;

Procedure PmwWrL(A, V : LongInt);
Var Q : PmwPL;
Begin
  Q := Pointer(A);
  Q^ := V;
End;

{ chaine terminee par 0 (au plus N caracteres si N >= 0) }
Function PmwStr(A, N : LongInt) : String;
Var S : String; C, L : LongInt;
Begin
  { WPC : une String tient au plus 254 caracteres (+ NUL dans ses 256
    octets) ; S + c reste a 254. La boucle compte donc elle-meme : un
    test Length(S) < 255 ne finissait jamais sur un texte de 255
    caracteres ou plus (A propos de Mon Zoo : le jeu gelait). }
  S := ''; L := 0;
  If A <> 0 Then
    While (L < 254) And ((N < 0) Or (L < N)) Do
    Begin
      C := PmwRdB(A + L);
      If (N < 0) And (C = 0) Then Break;
      S := S + Chr(C);
      Inc(L);
    End;
  PmwStr := S;
End;

Function PmwPutZ(A : LongInt; S : String) : LongInt;
Var K : LongInt;
Begin
  For K := 1 To Length(S) Do PmwWrB(A + K - 1, Ord(S[K]));
  PmwWrB(A + Length(S), 0);
  PmwPutZ := A;
End;

{ page 437 -> ANSI sous Windows (tel quel sous Pasdows 95) }
Const
  PmwAnsiOem : Array[128..255] Of Byte = (
    69, 63, 44, 102, 34, 46, 197, 206, 94, 63, 83, 60, 79, 63, 90, 63, 63,
    39, 39, 34, 34, 249, 45, 45, 126, 159, 115, 62, 111, 63, 122, 89, 255,
    173, 155, 156, 63, 157, 124, 21, 34, 169, 166, 174, 170, 45, 158, 196,
    248, 241, 253, 51, 39, 230, 20, 250, 44, 49, 167, 175, 172, 171, 63, 168,
    65, 65, 65, 65, 142, 143, 146, 128, 69, 144, 69, 69, 73, 73, 73, 73, 68,
    165, 79, 79, 79, 79, 153, 120, 79, 85, 85, 85, 154, 89, 63, 225, 133,
    160, 131, 97, 132, 134, 145, 135, 138, 130, 136, 137, 141, 161, 140, 139,
    63, 164, 149, 162, 147, 111, 148, 246, 111, 151, 163, 150, 129, 121, 63,
    152);
  { CLR_ 0 a 15 -> couleur VGA du PM d'OS2-0, en COLORREF (00BBGGRR) }
  PmwClrTab : Array[0..15] Of LongInt = ($AAAAAA, $FF5555, $5555FF, $FF55FF,
    $55FF55, $FFFF55, $55FFFF, $000000, $555555, $AA0000, $0000AA, $AA00AA,
    $00AA00, $AAAA00, $0055AA, $AAAAAA);

Function PmwWin(S : String) : String;
Var K, C : LongInt;
Begin
  If PmwOem = 0 Then
  Begin
    If Not PmwOAOk Then
    Begin
      For K := 0 To 255 Do PmwOA[K] := K;
      For K := 128 To 159 Do PmwOA[K] := Ord('?');
      For C := 255 DownTo 160 Do
        If PmwAnsiOem[C] >= 128 Then PmwOA[PmwAnsiOem[C]] := C;
      PmwOAOk := True;
    End;
    For K := 1 To Length(S) Do
      If Ord(S[K]) >= 128 Then S[K] := Chr(PmwOA[Ord(S[K])]);
  End;
  PmwWin := S;
End;

{ Pasdows 95 (ProductName du registre) : textes en page 437 }
Procedure PmwDetect;
Var K, T, N : LongInt; B : Array[0..63] Of Byte; S : String;
Begin
  PmwOem := 0;
  K := 0;
  If XwRegOpenKeyExA(LongInt($80000002), PmwPutZ(LongInt(@PmwZ), 'Software\Microsoft\Windows\CurrentVersion'),
                     0, $20019, LongInt(@K)) <> 0 Then Exit;
  N := 63; T := 0; B[0] := 0;
  If XwRegQueryValueExA(K, PmwPutZ(LongInt(@PmwZ), 'ProductName'), 0, LongInt(@T), LongInt(@B),
                        LongInt(@N)) = 0 Then
  Begin
    B[63] := 0;
    S := '';
    T := 0;
    While (T < 7) And (B[T] <> 0) Do Begin S := S + UpCase(Chr(B[T])); Inc(T); End;
    If S = 'PASDOWS' Then PmwOem := 1;
  End;
  PmwDummy := XwRegCloseKey(K);
End;

{ couleur de PM -> COLORREF }
Function PmwRgb(C : LongInt) : LongInt;
Begin
  If C = -1 Then PmwRgb := 0
  Else If C = -2 Then PmwRgb := $FFFFFF
  Else If (C >= 0) And (C <= 15) And (PmwRgbMode = 0) Then PmwRgb := PmwClrTab[C]
  Else If C >= 0 Then
    PmwRgb := ((C Shr 16) And 255) Or (C And $FF00) Or ((C And 255) Shl 16)
  Else PmwRgb := 0;
End;

{ plumes et pinceaux (petites antememoires par couleur) }
Function PmwPen(C : LongInt) : LongInt;
Var I, Old : LongInt;
Begin
  C := PmwRgb(C);
  For I := 0 To 15 Do
    If (PmwPenH[I] <> 0) And (PmwPenC[I] = C) Then Begin PmwPen := PmwPenH[I]; Exit; End;
  I := PmwPenN; PmwPenN := (PmwPenN + 1) And 15;
  Old := PmwPenH[I];
  PmwPenC[I] := C; PmwPenH[I] := XwCreatePen(0, 1, C);
  If Old <> 0 Then PmwDummy := XwDeleteObject(Old);
  PmwPen := PmwPenH[I];
End;

Function PmwBrush(C : LongInt) : LongInt;
Var I, Old : LongInt;
Begin
  C := PmwRgb(C);
  For I := 0 To 15 Do
    If (PmwBrH[I] <> 0) And (PmwBrC[I] = C) Then Begin PmwBrush := PmwBrH[I]; Exit; End;
  I := PmwBrN; PmwBrN := (PmwBrN + 1) And 15;
  Old := PmwBrH[I];
  PmwBrC[I] := C; PmwBrH[I] := XwCreateSolidBrush(C);
  If Old <> 0 Then PmwDummy := XwDeleteObject(Old);
  PmwBrush := PmwBrH[I];
End;

Procedure PmwUpdH;
Var R : Array[0..3] Of LongInt;
Begin
  If PmwCurH = 0 Then PmwCurH := PmwWnd;
  If PmwCurH = 0 Then Exit;
  R[3] := 0;
  If XwGetClientRect(PmwCurH, LongInt(@R)) <> 0 Then PmwCH := R[3];
End;

{ contexte pret pour PM : police OEM 8 x 16, texte opaque }
Function PmwSetup(Dc : LongInt) : LongInt;
Begin
  If Dc <> 0 Then
  Begin
    If PmwFontH <> 0 Then PmwDummy := XwSelectObject(Dc, PmwFontH);
    PmwDummy := XwSetBkMode(Dc, 2);
  End;
  PmwCurX := 0; PmwCurY := 0; PmwClr := 7; PmwRgbMode := 0;
  PmwUpdH;
  PmwSetup := Dc;
End;

{ rectangle de PM (bas gauche, haut droit exclus) -> rectangle Windows }
Procedure PmwRect(P, R : LongInt);
Begin
  PmwWrL(R, PmwRdL(P)); PmwWrL(R + 8, PmwRdL(P + 8));
  PmwWrL(R + 4, PmwCH - PmwRdL(P + 12)); PmwWrL(R + 12, PmwCH - PmwRdL(P + 4));
End;

{ --- etat du clavier : drapeaux KC_SHIFT, KC_CTRL, KC_ALT --- }
Function PmwShifts : LongInt;
Var F : LongInt;
Begin
  F := 0;
  If XwGetKeyState($10) < 0 Then F := F Or 8;
  If XwGetKeyState($11) < 0 Then F := F Or $10;
  If XwGetKeyState($12) < 0 Then F := F Or $20;
  PmwShifts := F;
End;

{ touche virtuelle de Windows -> VK_ de PM (0 : aucune) }
Function PmwVk(V, Lp : LongInt) : LongInt;
Begin
  Case V Of
    $03 : PmwVk := $04;
    $08 : PmwVk := $05;
    $09 : If XwGetKeyState($10) < 0 Then PmwVk := $07 Else PmwVk := $06;
    $0D : If (Lp And $01000000) <> 0 Then PmwVk := $1E Else PmwVk := $08;
    $10 : PmwVk := $09;
    $11 : PmwVk := $0A;
    $12 : PmwVk := $0B;
    $13 : PmwVk := $0D;
    $14 : PmwVk := $0E;
    $1B : PmwVk := $0F;
    $20 : PmwVk := $10;
    $21 : PmwVk := $11;
    $22 : PmwVk := $12;
    $23 : PmwVk := $13;
    $24 : PmwVk := $14;
    $25 : PmwVk := $15;
    $26 : PmwVk := $16;
    $27 : PmwVk := $17;
    $28 : PmwVk := $18;
    $2C : PmwVk := $19;
    $2D : PmwVk := $1A;
    $2E : PmwVk := $1B;
    $91 : PmwVk := $1C;
    $90 : PmwVk := $1D;
    $70..$7B : PmwVk := V - $70 + $20;
  Else
    PmwVk := 0;
  End;
End;

{ --- procedure de la fenetre : messages de Windows -> messages de PM --- }
Function PmwCall(H, M, Mp1, Mp2 : LongInt; Var Def : Boolean) : LongInt;
Var SDef : Boolean; SMsg, R : LongInt;
Begin
  SDef := PmwDef; SMsg := PmwPmMsg;
  PmwDef := False; PmwPmMsg := M;
  R := PmwDispatch(PmwProcOf(H), H, M, Mp1, Mp2);
  Def := PmwDef;
  PmwDef := SDef; PmwPmMsg := SMsg;
  PmwCall := R;
End;

Function PmwProc(H, Msg, WP, LP : LongInt) : LongInt; stdcall;
Var M, Mp1, Mp2, Fl, V, C, Sc, R : LongInt; Def, Go : Boolean;
Begin
  If PmwWnd = 0 Then PmwWnd := H;
  Go := True; M := 0; Mp1 := 0; Mp2 := 0;
  Sc := (LP Shr 16) And 255;
  Case Msg Of
    $0001 : M := $0001;                                   { WM_CREATE }
    $0002 : M := $0002;                                   { WM_DESTROY }
    $0005 :
      Begin
        If (H = PmwCurH) Or (PmwCurH = 0) Then PmwCH := (LP Shr 16) And $FFFF;
        PmwPlaceKids(H);
        M := $0007; Mp2 := LP;                            { WM_SIZE }
      End;
    $000F : M := $0023;                                   { WM_PAINT }
    $0010 : M := $0029;                                   { WM_CLOSE }
    $0014 : Begin PmwProc := 1; Exit; End;                { WM_ERASEBKGND }
    $0111 :
      If LP = 0 Then
      Begin
        M := $0020; Mp1 := WP And $FFFF;                  { WM_COMMAND }
        If ((WP Shr 16) And $FFFF) = 1 Then Mp2 := 3 Else Mp2 := 2;
      End
      Else If ((WP Shr 16) And $FFFF) = 0 Then
      Begin
        M := $0020; Mp1 := WP And $FFFF;                  { bouton : }
        Mp2 := 1 Or (1 Shl 16);                           { CMDSRC_PUSHBUTTON }
        PmwDummy := XwSetFocus(H);
      End
      Else Go := False;
    $0113 : Begin M := $0024; Mp1 := WP; End;             { WM_TIMER }
    $0200..$0206 :
      Begin
        Case Msg Of
          $0200 : M := $0070;                             { WM_MOUSEMOVE }
          $0201 : M := $0071;                             { WM_BUTTON1DOWN }
          $0202 : M := $0072;
          $0203 : M := $0073;
          $0204 : M := $0074;                             { WM_BUTTON2DOWN }
          $0205 : M := $0075;
          $0206 : M := $0076;
        End;
        Mp1 := (LP And $FFFF) Or (((PmwHeight(H) - 1 - ((LP Shr 16) And $FFFF)) And $FFFF) Shl 16);
      End;
    $0100, $0104 :                                        { WM_KEYDOWN }
      Begin
        V := PmwVk(WP, LP);
        { touches qui donnent un caractere : WM_CHAR suivra }
        If (V = 0) Or (WP = $08) Or (WP = $09) Or (WP = $0D) Or (WP = $1B) Or (WP = $20) Then Go := False
        Else
        Begin
          Fl := 2 Or 4 Or PmwShifts;
          If Msg = $0104 Then Fl := Fl Or $20;
          If (LP And $40000000) <> 0 Then Fl := Fl Or $80;
          M := $007A; Mp1 := Fl Or (1 Shl 16) Or (Sc Shl 24); Mp2 := V Shl 16;
        End;
      End;
    $0101, $0105 :                                        { WM_KEYUP }
      Begin
        V := PmwVk(WP, LP);
        Fl := $40 Or 4 Or $80 Or PmwShifts;
        If V <> 0 Then Fl := Fl Or 2;
        If Msg = $0105 Then Fl := Fl Or $20;
        M := $007A; Mp1 := Fl Or (1 Shl 16) Or (Sc Shl 24); Mp2 := V Shl 16;
      End;
    $0102, $0106 :                                        { WM_CHAR }
      Begin
        C := WP And 255;
        Fl := 1 Or 4 Or PmwShifts;
        If Msg = $0106 Then Fl := Fl Or $20;
        If (LP And $40000000) <> 0 Then Fl := Fl Or $80;
        V := 0;
        Case C Of
          8 : V := $05;
          9 : If (Fl And 8) <> 0 Then V := $07 Else V := $06;
          10, 13 : If (LP And $01000000) <> 0 Then V := $1E Else V := $08;
          27 : V := $0F;
          32 : V := $10;
        End;
        { Ctrl+lettre : la lettre, avec KC_CTRL (comme PM) }
        If ((Fl And $10) <> 0) And (C >= 1) And (C <= 26) And (V = 0) Then C := C + 96;
        If V <> 0 Then Fl := Fl Or 2;
        M := $007A; Mp1 := Fl Or (1 Shl 16) Or (Sc Shl 24); Mp2 := C Or (V Shl 16);
      End;
    $8000..$BFFF :                                        { WinPostMsg }
      Begin
        PmwProc := PmwCall(H, Msg - $8000, WP, LP, Def);
        Exit;
      End;
  Else
    Go := False;
  End;
  If Not Go Then
  Begin
    PmwProc := XwDefWindowProcA(H, Msg, WP, LP);
    Exit;
  End;
  R := PmwCall(H, M, Mp1, Mp2, Def);
  If Def Then
  Begin
    If Msg = $0010 Then XwPostQuitMessage(0)
    Else R := XwDefWindowProcA(H, Msg, WP, LP);
  End;
  PmwProc := R;
End;

{ --- PMWIN --- }
{ Police des textes (WinDrawText, GpiCharStringAt, VioGetFont). Pasdows 95
  donne la police 8 x 16 de l'ecran sous le nom Terminal. Windows (95 a 11)
  n'a pas de Terminal 8 x 16 (tailles 8 x 8, 8 x 12, 10 x 18, 12 x 16...) :
  il en prenait une autre, plus large ou plus haute, et les caracteres
  sortaient coupes et decales. On y demande donc Terminal 8 x 12 (police
  OEM des fenetres DOS, page 437/850, toujours presente), centree dans la
  cellule de 8 x 16 ; sa taille reelle est verifiee (GetTextMetrics) et, a
  defaut, on prend Lucida Console (TrueType, jeu OEM, sans lissage). }
Function PmwFontTry(H, W, Q : LongInt; Face : String) : Boolean;
Var Dc, Old, F : LongInt; Tm : Array[0..15] Of LongInt;
Begin
  PmwFontTry := False;
  F := XwCreateFontA(H, W, 0, 0, 400, 0, 0, 0, 255, 0, 0, Q, 1, PmwPutZ(LongInt(@PmwZ), Face));
  If F = 0 Then Exit;
  Dc := XwGetDC(0);
  Old := XwSelectObject(Dc, F);
  FillChar(Tm, SizeOf(Tm), 0);
  PmwDummy := XwGetTextMetricsA(Dc, LongInt(@Tm));
  PmwDummy := XwSelectObject(Dc, Old);
  PmwDummy := XwReleaseDC(0, Dc);
  { Tm[0] hauteur, Tm[1] au-dessus de la base, Tm[5] et Tm[6] largeurs }
  If (Tm[0] >= 8) And (Tm[0] <= 16) And (Tm[5] = 8) And (Tm[6] <= 9) Then
  Begin
    PmwFontH := F;
    PmwFontDy := (16 - Tm[0]) Div 2;
    PmwFontAsc := Tm[1];
    PmwFontTry := True;
  End
  Else PmwDummy := XwDeleteObject(F);
End;

Procedure PmwFontSel;
Begin
  PmwFontDy := 0; PmwFontAsc := 12;
  If PmwOem <> 1 Then
  Begin
    If PmwFontTry(12, 8, 0, 'Terminal') Then Exit;
    If PmwFontTry(16, 8, 3, 'Lucida Console') Then Exit;
    If PmwFontTry(14, 8, 3, 'Lucida Console') Then Exit;
    If PmwFontTry(16, 8, 3, 'Courier New') Then Exit;
  End;
  PmwFontDy := 0; PmwFontAsc := 12;
  PmwFontH := XwCreateFontA(16, 8, 0, 0, 400, 0, 0, 0, 255, 0, 0, 0, 1, PmwPutZ(LongInt(@PmwZ), 'Terminal'));
End;

Function WinInitialize(Fl : LongInt) : LongInt;
Begin
  PmwInst := XwGetModuleHandleA(0);
  PmwDetect;
  PmwFontSel;
  PmwNullBr := XwGetStockObject(5);
  WinInitialize := 1;
End;

Function WinCreateMsgQueue(Hab, N : LongInt) : LongInt;
Begin
  WinCreateMsgQueue := 1;
End;

Function WinGetMsg(Hab, P, HF, First, Last : LongInt) : LongInt;
Var R : LongInt;
Begin
  R := XwGetMessageA(LongInt(@PmwMsg), 0, 0, 0);
  If R > 0 Then
  Begin
    PmwDummy := XwTranslateMessage(LongInt(@PmwMsg));
    If P <> 0 Then
    Begin
      PmwWrL(P, PmwMsg[0]); PmwWrL(P + 4, PmwMsg[1]); PmwWrL(P + 8, PmwMsg[2]); PmwWrL(P + 12, PmwMsg[3]);
    End;
    WinGetMsg := 1;
  End
  Else WinGetMsg := 0;
End;

Function WinDispatchMsg(Hab, P : LongInt) : LongInt;
Begin
  WinDispatchMsg := XwDispatchMessageA(LongInt(@PmwMsg));
End;

Function WinRegisterClass(Hab, PName, Proc, Style, Cb : LongInt) : LongInt;
Var C : Array[0..9] Of LongInt;
Begin
  PmwDummy := PmwPutZ(LongInt(@PmwZ2), PmwStr(PName, -1));
  If PmwClCnt < 8 Then
  Begin
    PmwClN[PmwClCnt] := PmwStr(PName, -1); PmwClP[PmwClCnt] := Proc; Inc(PmwClCnt);
  End;
  C[0] := 8; { CS_DBLCLKS }
  If (Style And 4) <> 0 Then C[0] := C[0] Or 3;
  C[1] := LongInt(@PmwProc); C[2] := 0; C[3] := 0; C[4] := PmwInst; C[5] := 0;
  C[6] := XwLoadCursorA(0, 32512); C[7] := 0; C[8] := 0; C[9] := LongInt(@PmwZ2);
  WinRegisterClass := Ord(XwRegisterClassA(LongInt(@C)) <> 0);
End;

{ FCF_TITLEBAR 1, SYSMENU 2, SIZEBORDER 8, MINBUTTON 10h, MAXBUTTON 20h }
Function WinCreateStdWindow(HPar, Style, PFl, PCls, PTitle, CStyle, Hmod, Id, PClient : LongInt) : LongInt;
Var F, S, H, I : LongInt; Cn : String;
Begin
  F := 0;
  If PFl <> 0 Then F := PmwRdL(PFl);
  Cn := PmwStr(PCls, -1);
  PmwNewP := 0;
  For I := 0 To PmwClCnt - 1 Do
    If PmwClN[I] = Cn Then PmwNewP := PmwClP[I];
  S := 0;
  If (F And 1) <> 0 Then S := S Or $00C00000;
  If (F And 2) <> 0 Then S := S Or $00080000;
  If (F And 8) <> 0 Then S := S Or $00040000;
  If (F And $10) <> 0 Then S := S Or $00020000;
  If (F And $20) <> 0 Then S := S Or $00010000;
  If (F And $200) <> 0 Then S := S Or $00400000;       { FCF_DLGBORDER }
  If PmwWnd = 0 Then PmwStyle := S;
  PmwDummy := PmwPutZ(LongInt(@PmwZ2), PmwStr(PCls, -1));
  H := XwCreateWindowExA(0, LongInt(@PmwZ2), PmwPutZ(LongInt(@PmwZ), PmwWin(PmwStr(PTitle, -1))), S,
                         LongInt($80000000), 0, 320, 200, 0, 0, PmwInst, 0);
  PmwDummy := PmwProcOf(H);
  PmwNewP := 0;
  If PmwWnd = 0 Then PmwWnd := H;
  If PClient <> 0 Then PmwWrL(PClient, H);
  PmwUpdH;
  If (Style And LongInt($80000000)) <> 0 Then PmwDummy := XwShowWindow(H, 1);
  WinCreateStdWindow := H;
End;

Function WinDestroyWindow(H : LongInt) : LongInt;
Var I, J : LongInt;
Begin
  WinDestroyWindow := XwDestroyWindow(H);
  J := 0;
  For I := 0 To PmwKidN - 1 Do
    If (PmwKidPar[I] <> H) And (PmwKid[I] <> H) Then
    Begin
      PmwKid[J] := PmwKid[I]; PmwKidPar[J] := PmwKidPar[I];
      PmwKidX[J] := PmwKidX[I]; PmwKidY[J] := PmwKidY[I];
      PmwKidW[J] := PmwKidW[I]; PmwKidH[J] := PmwKidH[I];
      Inc(J);
    End;
  PmwKidN := J;
  J := 0;
  For I := 0 To PmwHn - 1 Do
    If PmwHw[I] <> H Then Begin PmwHw[J] := PmwHw[I]; PmwHp[J] := PmwHp[I]; Inc(J); End;
  PmwHn := J;
  If PmwCurH = H Then PmwCurH := PmwWnd;
End;

{ traitement par defaut : laisse a DefWindowProcA par PmwProc ; WM_CLOSE
  de PM : WM_QUIT }
Function WinDefWindowProc(H, Msg, Mp1, Mp2 : LongInt) : LongInt;
Begin
  If Msg = PmwPmMsg Then PmwDef := True
  Else If Msg = $0029 Then XwPostQuitMessage(0);
  WinDefWindowProc := 0;
End;

Function WinBeginPaint(H, Hps, P : LongInt) : LongInt;
Var Dc : LongInt; R : Array[0..3] Of LongInt;
Begin
  Dc := XwBeginPaint(H, LongInt(@PmwPs));
  PmwInPaint := True;
  PmwPaintH := H; PmwCurH := H;
  PmwDummy := PmwSetup(Dc);
  If P <> 0 Then
  Begin
    R[0] := PmwPs[2]; R[1] := PmwPs[3]; R[2] := PmwPs[4]; R[3] := PmwPs[5];
    PmwWrL(P, R[0]); PmwWrL(P + 8, R[2]);
    PmwWrL(P + 4, PmwCH - R[3]); PmwWrL(P + 12, PmwCH - R[1]);
  End;
  WinBeginPaint := Dc;
End;

Function WinEndPaint(Hps : LongInt) : LongInt;
Begin
  If PmwInPaint Then PmwDummy := XwEndPaint(PmwPaintH, LongInt(@PmwPs));
  PmwInPaint := False;
  WinEndPaint := 1;
End;

Function WinGetPS(H : LongInt) : LongInt;
Begin
  PmwCurH := H;
  WinGetPS := PmwSetup(XwGetDC(H));
End;

Function WinReleasePS(Hps : LongInt) : LongInt;
Begin
  WinReleasePS := XwReleaseDC(PmwCurH, Hps);
End;

Function WinFillRect(Hps, P, C : LongInt) : LongInt;
Var R : Array[0..3] Of LongInt;
Begin
  WinFillRect := 0;
  If P = 0 Then Exit;
  PmwRect(P, LongInt(@R));
  WinFillRect := XwFillRect(Hps, LongInt(@R), PmwBrush(C));
End;

{ WinDrawText : une ligne de caracteres de 8 x 16, comme le PM d'OS2-0 ;
  DT_QUERYEXTENT 2, DT_CENTER 100h, DT_RIGHT 200h, DT_VCENTER 400h,
  DT_BOTTOM 800h, DT_HALFTONE 1000h, DT_MNEMONIC 2000h, DT_WORDBREAK
  4000h, DT_ERASERECT 8000h }
Function WinDrawText(Hps, Cch, P, PR, Fg, Bg, Fl : LongInt) : LongInt;
Var X1, Y1, X2, Y2, N, W, X, Y, J, Ch, Drawn, Fc, Bc : LongInt;
    S, T : String; Mn : Boolean; R : Array[0..3] Of LongInt;
Begin
  WinDrawText := 0;
  If PR = 0 Then Exit;
  S := PmwStr(P, Cch);
  X1 := PmwRdL(PR); Y1 := PmwRdL(PR + 4); X2 := PmwRdL(PR + 8); Y2 := PmwRdL(PR + 12);
  T := '';
  For J := 1 To Length(S) Do
    If Not (((Fl And $2000) <> 0) And (S[J] = '~')) Then T := T + S[J];
  N := Length(T);
  If (Fl And $4000) <> 0 Then
    If N * 8 > X2 - X1 Then
    Begin
      N := (X2 - X1) Div 8;
      J := N;
      While (J > 0) And (T[J + 1] <> ' ') Do Dec(J);
      If J > 0 Then N := J;
    End;
  W := N * 8;
  If (Fl And $100) <> 0 Then X := X1 + ((X2 - X1) - W) Div 2
  Else If (Fl And $200) <> 0 Then X := X2 - W
  Else X := X1;
  If (Fl And $400) <> 0 Then Y := Y1 + ((Y2 - Y1) - 16) Div 2
  Else If (Fl And $800) <> 0 Then Y := Y1
  Else Y := Y2 - 16;
  If (Fl And 2) <> 0 Then
  Begin
    PmwWrL(PR, X); PmwWrL(PR + 4, Y); PmwWrL(PR + 8, X + W); PmwWrL(PR + 12, Y + 16);
    WinDrawText := N;
    Exit;
  End;
  If (Fl And $1000) <> 0 Then Fg := 8;
  Fc := PmwRgb(Fg); Bc := PmwRgb(Bg);
  If (Fl And $8000) <> 0 Then
  Begin
    PmwRect(PR, LongInt(@R));
    PmwDummy := XwFillRect(Hps, LongInt(@R), PmwBrush(Bg));
  End;
  PmwDummy := XwSetTextColor(Hps, Fc);
  PmwDummy := XwSetBkColor(Hps, Bc);
  Drawn := 0;
  Mn := False;
  J := 1;
  While (J <= Length(S)) And (Drawn < N) Do
  Begin
    Ch := Ord(S[J]);
    If ((Fl And $2000) <> 0) And (Ch = 126) Then Mn := True
    Else
    Begin
      If (X >= X1) And (X + 8 <= X2) Then
      Begin
        PmwWrB(LongInt(@PmwZ2), Ch);
        If (PmwFontDy <> 0) And (XwGetBkMode(Hps) = 2) Then
        Begin
          { fond de toute la cellule de 8 x 16, comme la police de PM }
          R[0] := X; R[1] := PmwCH - Y - 16; R[2] := X + 8; R[3] := PmwCH - Y;
          PmwDummy := XwExtTextOutA(Hps, X, PmwCH - Y - 16 + PmwFontDy, 2, LongInt(@R),
                                    LongInt(@PmwZ2), 1, 0);
        End
        Else
          PmwDummy := XwTextOutA(Hps, X, PmwCH - Y - 16 + PmwFontDy, LongInt(@PmwZ2), 1);
        If Mn Then
        Begin
          PmwDummy := XwSelectObject(Hps, PmwPen(Fg));
          PmwDummy := XwMoveToEx(Hps, X, PmwCH - Y - 2, 0);
          PmwDummy := XwLineTo(Hps, X + 8, PmwCH - Y - 2);
        End;
      End;
      X := X + 8;
      Inc(Drawn);
      Mn := False;
    End;
    Inc(J);
  End;
  WinDrawText := J - 1;
End;

Function WinInvalidateRect(H, P, Inc : LongInt) : LongInt;
Var R : Array[0..3] Of LongInt;
Begin
  If P = 0 Then WinInvalidateRect := XwInvalidateRect(H, 0, 0)
  Else
  Begin
    PmwCurH := H;
    PmwUpdH;
    PmwRect(P, LongInt(@R));
    WinInvalidateRect := XwInvalidateRect(H, LongInt(@R), 0);
  End;
End;

Function WinQueryWindowRect(H, P : LongInt) : LongInt;
Var R : Array[0..3] Of LongInt;
Begin
  R[0] := 0; R[1] := 0; R[2] := 0; R[3] := 0;
  PmwDummy := XwGetClientRect(H, LongInt(@R));
  PmwWrL(P, 0); PmwWrL(P + 4, 0); PmwWrL(P + 8, R[2]); PmwWrL(P + 12, R[3]);
  WinQueryWindowRect := 1;
End;

{ bords du cadre : rectangle de la zone client <-> rectangle du cadre }
Function WinCalcFrameRect(H, P, FClient : LongInt) : LongInt;
Var R : Array[0..3] Of LongInt; Dl, Dt, Dr, Db : LongInt;
Begin
  R[0] := 0; R[1] := 0; R[2] := 100; R[3] := 100;
  If (H <> 0) And (H <> PmwWnd) Then
    PmwDummy := XwAdjustWindowRectEx(LongInt(@R), XwGetWindowLongA(H, -16), Ord(XwGetMenu(H) <> 0), 0)
  Else PmwDummy := XwAdjustWindowRectEx(LongInt(@R), PmwStyle, Ord(PmwMenu <> 0), 0);
  Dl := -R[0]; Dt := -R[1]; Dr := R[2] - 100; Db := R[3] - 100;
  If FClient = 0 Then
  Begin
    PmwWrL(P, PmwRdL(P) - Dl); PmwWrL(P + 8, PmwRdL(P + 8) + Dr);
    PmwWrL(P + 4, PmwRdL(P + 4) - Db); PmwWrL(P + 12, PmwRdL(P + 12) + Dt);
  End
  Else
  Begin
    PmwWrL(P, PmwRdL(P) + Dl); PmwWrL(P + 8, PmwRdL(P + 8) - Dr);
    PmwWrL(P + 4, PmwRdL(P + 4) + Db); PmwWrL(P + 12, PmwRdL(P + 12) - Dt);
  End;
  WinCalcFrameRect := 1;
End;

{ SWP_SIZE 1, MOVE 2, ZORDER 4, SHOW 8, HIDE 10h, ACTIVATE 80h ;
  Y de PM : bas de la fenetre depuis le bas de l'ecran }
Function WinSetWindowPos(H, HB, X, Y, Cx, Cy, Fl : LongInt) : LongInt;
Var F, I : LongInt; R : Array[0..3] Of LongInt;
Begin
  For I := 0 To PmwKidN - 1 Do
    If PmwKid[I] = H Then
    Begin
      If (Fl And 2) <> 0 Then Begin PmwKidX[I] := X; PmwKidY[I] := Y; End;
      If (Fl And 1) <> 0 Then Begin PmwKidW[I] := Cx; PmwKidH[I] := Cy; End;
      PmwPlaceKids(PmwKidPar[I]);
      If (Fl And 8) <> 0 Then PmwDummy := XwShowWindow(H, 5);
      If (Fl And $10) <> 0 Then PmwDummy := XwShowWindow(H, 0);
      WinSetWindowPos := 1;
      Exit;
    End;
  F := 0;
  If (Fl And 1) = 0 Then
  Begin
    F := F Or 1;
    PmwDummy := XwGetWindowRect(H, LongInt(@R));
    Cy := R[3] - R[1];
  End;
  If (Fl And 2) = 0 Then F := F Or 2;
  If (Fl And 4) = 0 Then F := F Or 4;
  If (Fl And 8) <> 0 Then F := F Or $40;
  If (Fl And $10) <> 0 Then F := F Or $80;
  If (Fl And $80) = 0 Then F := F Or $10;
  WinSetWindowPos := XwSetWindowPos(H, 0, X, XwGetSystemMetrics(1) - Y - Cy, Cx, Cy, F);
  If (Fl And $80) <> 0 Then PmwDummy := XwSetForegroundWindow(H);
  PmwPlaceKids(H);
  PmwUpdH;
End;

{ boutons MB_ de PM -> MB_ de Windows ; MBID_ = ID de Windows }
Var
  PmwMB : Array[0..4095] Of Byte;  { texte d une boite de message }

Function WinMessageBox(HPar, HOwn, PText, PCap, Id, Fl : LongInt) : LongInt;
Var T, I, K, C : LongInt; S : String;
Begin
  Case Fl And 15 Of
    0, 7 : T := 0;
    1, 6 : T := 1;
    2 : T := 5;
    3 : T := 2;
    4 : T := 4;
    5 : T := 3;
  Else
    T := 0;
  End;
  Case Fl And $F0 Of
    $10 : I := $20;
    $20 : I := $30;
    $30 : I := $40;
    $40 : I := $10;
  Else
    I := 0;
  End;
  T := T Or I Or (Fl And $300);
  { le texte entier (A propos, Regles... depassent 254 caracteres) est
    copie octet par octet, converti en ANSI sous Windows }
  K := 0;
  If PText <> 0 Then
    While K < 4095 Do
    Begin
      C := PmwRdB(PText + K);
      If C = 0 Then Break;
      If C >= 128 Then
      Begin
        S := PmwWin(Chr(C));
        C := Ord(S[1]);
      End;
      PmwMB[K] := C;
      Inc(K);
    End;
  PmwMB[K] := 0;
  PmwDummy := PmwPutZ(LongInt(@PmwZ2), PmwWin(PmwStr(PCap, -1)));
  If (HOwn = 0) Or (HOwn = 1) Then HOwn := PmwWnd;
  WinMessageBox := XwMessageBoxA(HOwn, LongInt(@PmwMB), LongInt(@PmwZ2), T);
End;

Function WinPostMsg(H, Msg, Mp1, Mp2 : LongInt) : LongInt;
Begin
  If Msg = $002A Then
  Begin
    XwPostQuitMessage(0);
    WinPostMsg := 1;
  End
  Else WinPostMsg := XwPostMessageA(H, $8000 + (Msg And $3FFF), Mp1, Mp2);
End;

{ MM_SETITEMATTR 192h : MIA_CHECKED 2000h, MIA_DISABLED 4000h }
Function WinSendMsg(H, Msg, Mp1, Mp2 : LongInt) : LongInt;
Var Id, Msk, V : LongInt;
Begin
  WinSendMsg := 0;
  If (H = PmwMenu) And (H <> 0) Then
  Begin
    If Msg = $0192 Then
    Begin
      Id := Mp1 And $FFFF; Msk := Mp2 And $FFFF; V := (Mp2 Shr 16) And $FFFF;
      If (Msk And $2000) <> 0 Then
        If (V And $2000) <> 0 Then PmwDummy := XwCheckMenuItem(H, Id, 8)
        Else PmwDummy := XwCheckMenuItem(H, Id, 0);
      If (Msk And $4000) <> 0 Then
        If (V And $4000) <> 0 Then PmwDummy := XwEnableMenuItem(H, Id, 1)
        Else PmwDummy := XwEnableMenuItem(H, Id, 0);
      WinSendMsg := 1;
    End;
    Exit;
  End;
  If Msg = $002A Then XwPostQuitMessage(0)
  Else WinSendMsg := XwSendMessageA(H, $8000 + (Msg And $3FFF), Mp1, Mp2);
End;

{ gabarit de menu (taille, 0, nombre d'articles ; articles : style,
  attributs, identifiant, texte ; sous-menu : gabarit a la suite) }
Procedure PmwMenuParse(A, Menu : LongInt);
Var N, I, St, At, Id, P, Sub, F, K : LongInt; S : String;
Begin
  N := PmwRdW(A + 4);
  P := A + 6;
  For I := 1 To N Do
  Begin
    St := PmwRdW(P); At := PmwRdW(P + 2); Id := PmwRdW(P + 4);
    P := P + 6;
    S := '';
    If (St And 4) = 0 Then
    Begin
      While PmwRdB(P) <> 0 Do
      Begin
        If Length(S) < 250 Then S := S + Chr(PmwRdB(P));
        Inc(P);
      End;
      Inc(P);
    End;
    For K := 1 To Length(S) Do If S[K] = '~' Then S[K] := '&';
    S := PmwWin(S);
    If (St And $10) <> 0 Then
    Begin
      Sub := XwCreatePopupMenu;
      PmwMenuParse(P, Sub);
      P := P + PmwRdW(P);
      PmwDummy := XwAppendMenuA(Menu, $10, Sub, PmwPutZ(LongInt(@PmwZ), S));
    End
    Else If (St And 4) <> 0 Then PmwDummy := XwAppendMenuA(Menu, $800, 0, 0)
    Else
    Begin
      F := 0;
      If (At And $2000) <> 0 Then F := F Or 8;
      If (At And $4000) <> 0 Then F := F Or 1;
      PmwDummy := XwAppendMenuA(Menu, F, Id, PmwPutZ(LongInt(@PmwZ), S));
    End;
  End;
End;

Function WinCreateMenu(HPar, P : LongInt) : LongInt;
Var M : LongInt;
Begin
  M := XwCreateMenu;
  PmwMenuParse(P, M);
  PmwDummy := XwSetMenu(HPar, M);
  PmwDummy := XwDrawMenuBar(HPar);
  PmwMenu := M;
  PmwUpdH;
  WinCreateMenu := M;
End;

{ SV_CXSCREEN 20, SV_CYSCREEN 21 }
Function WinQuerySysValue(HD, Ix : LongInt) : LongInt;
Begin
  Case Ix Of
    20 : WinQuerySysValue := XwGetSystemMetrics(0);
    21 : WinQuerySysValue := XwGetSystemMetrics(1);
  Else
    WinQuerySysValue := 0;
  End;
End;

{ WA_WARNING 0, WA_NOTE 1, WA_ERROR 2 }
Function WinAlarm(HD, Typ : LongInt) : LongInt;
Begin
  Case Typ Of
    1 : PmwDummy := XwMessageBeep($40);
    2 : PmwDummy := XwMessageBeep($10);
  Else
    PmwDummy := XwMessageBeep($30);
  End;
  WinAlarm := 1;
End;

Function WinStartTimer(Hab, H, Id, Ms : LongInt) : LongInt;
Begin
  WinStartTimer := XwSetTimer(H, Id, Ms, 0);
End;

Function WinStopTimer(Hab, H, Id : LongInt) : LongInt;
Begin
  WinStopTimer := XwKillTimer(H, Id);
End;

Function WinSetFocus(HD, H : LongInt) : LongInt;
Begin
  PmwDummy := XwSetFocus(H);
  WinSetFocus := 1;
End;

{ FID_MENU 8005h, FID_CLIENT 8008h }
Function WinWindowFromID(H, Id : LongInt) : LongInt;
Begin
  If Id = $8005 Then WinWindowFromID := PmwMenu
  Else WinWindowFromID := H;
End;

Function WinQueryActiveWindow(HD : LongInt) : LongInt;
Begin
  WinQueryActiveWindow := XwGetActiveWindow;
End;

Function WinQueryFocus(HD : LongInt) : LongInt;
Begin
  WinQueryFocus := XwGetFocus;
End;

{ capture de la souris : H = 0 la relache }
Function WinSetCapture(HD, H : LongInt) : LongInt;
Begin
  If H <> 0 Then PmwDummy := XwSetCapture(PmwWnd)
  Else PmwDummy := XwReleaseCapture;
  WinSetCapture := 1;
End;

{ titre de la fenetre (texte en page 437, ANSI sous Windows) }
Function WinSetWindowText(H, P : LongInt) : LongInt;
Begin
  WinSetWindowText := XwSetWindowTextA(PmwWnd,
    PmwPutZ(LongInt(@PmwZ), PmwWin(PmwStr(P, -1))));
End;

{ WinCreateWindow : boutons (WC_BUTTON FFFF0003h) ; BS_DEFAULT 400h ;
  coordonnees de PM depuis le bas de la fenetre mere }
Function WinCreateWindow(HPar, PCls, PName, Style, X, Y, Cx, Cy, HOwn, HBehind, Id, PCtl, PPres : LongInt) : LongInt;
Var S : String; K, St, H : LongInt;
Begin
  WinCreateWindow := 0;
  If (PCls <> LongInt($FFFF0003)) Or (PmwKidN >= 16) Then Exit;
  S := PmwStr(PName, -1);
  For K := 1 To Length(S) Do If S[K] = '~' Then S[K] := '&';
  St := $40000000 Or $00010000;                        { WS_CHILD, WS_TABSTOP }
  If (Style And LongInt($80000000)) <> 0 Then St := St Or $10000000;
  If (Style And $400) <> 0 Then St := St Or 1;         { BS_DEFPUSHBUTTON }
  H := XwCreateWindowExA(0, PmwPutZ(LongInt(@PmwZ2), 'BUTTON'), PmwPutZ(LongInt(@PmwZ), PmwWin(S)), St,
                         X, PmwHeight(HPar) - Y - Cy, Cx, Cy, HPar, Id, PmwInst, 0);
  If H = 0 Then Exit;
  PmwKid[PmwKidN] := H; PmwKidPar[PmwKidN] := HPar;
  PmwKidX[PmwKidN] := X; PmwKidY[PmwKidN] := Y; PmwKidW[PmwKidN] := Cx; PmwKidH[PmwKidN] := Cy;
  Inc(PmwKidN);
  WinCreateWindow := H;
End;

Function WinEnableWindow(H, En : LongInt) : LongInt;
Begin
  PmwDummy := XwEnableWindow(H, Ord(En <> 0));
  WinEnableWindow := 1;
End;

Function WinSetActiveWindow(HD, H : LongInt) : LongInt;
Begin
  PmwDummy := XwSetActiveWindow(H);
  PmwDummy := XwSetForegroundWindow(H);
  WinSetActiveWindow := 1;
End;

{ --- DOSCALLS --- }
Function DosSleep(Ms : LongInt) : LongInt;
Begin
  XwSleep(Ms);
  DosSleep := 0;
End;

{ QSV_MS_COUNT (14) : millisecondes depuis le demarrage }
Function DosQuerySysInfo(IStart, ILast, PBuf, CbBuf : LongInt) : LongInt;
Var I : LongInt;
Begin
  For I := IStart To ILast Do
    If (I = 14) And (CbBuf >= (I - IStart + 1) * 4) Then PmwWrL(PBuf + (I - IStart) * 4, XwTickCount);
  DosQuerySysInfo := 0;
End;

Var
  PmwEnv : Array[0..259] Of Byte;

{ DosScanEnv : valeur d'une variable d'environnement ; PVal recoit
  l'adresse de la chaine (203 : variable absente) }
Function DosScanEnv(PName, PVal : LongInt) : LongInt;
Var N : LongInt;
Begin
  PmwEnv[0] := 0;
  N := XwGetEnvironmentVariableA(PName, LongInt(@PmwEnv), 259);
  If (N <= 0) Or (N > 259) Then
  Begin
    DosScanEnv := 203;
    Exit;
  End;
  PmwWrL(PVal, LongInt(@PmwEnv));
  DosScanEnv := 0;
End;

{ --- PMGPI --- }
{ table des couleurs : LCOLF_RGB (3) -> couleurs de GpiSetColor en RVB }
Function GpiCreateLogColorTable(Hps, Opt, Fmt, St, N, P : LongInt) : LongInt;
Begin
  PmwRgbMode := Ord(Fmt = 3);
  GpiCreateLogColorTable := 1;
End;

{ GpiCharStringAt : texte (police 8 x 16) pose sur sa ligne de base au
  point P de PM, fond transparent }
Function GpiCharStringAt(Hps, PPt, N, P : LongInt) : LongInt;
Var X, Y : LongInt;
Begin
  X := PmwRdL(PPt); Y := PmwRdL(PPt + 4);
  PmwDummy := XwSetTextColor(Hps, PmwRgb(PmwClr));
  PmwDummy := XwSetBkMode(Hps, 1);
  PmwDummy := PmwPutZ(LongInt(@PmwZ2), PmwStr(P, N));
  PmwDummy := XwTextOutA(Hps, X, PmwCH - 1 - Y - PmwFontAsc, LongInt(@PmwZ2), N);
  PmwDummy := XwSetBkMode(Hps, 2);
  PmwCurX := X + N * 8; PmwCurY := Y;
  GpiCharStringAt := 1;
End;

Function GpiSetColor(Hps, C : LongInt) : LongInt;
Begin
  PmwClr := C;
  GpiSetColor := 1;
End;

Function GpiMove(Hps, P : LongInt) : LongInt;
Begin
  PmwCurX := PmwRdL(P); PmwCurY := PmwRdL(P + 4);
  GpiMove := 1;
End;

Function GpiLine(Hps, P : LongInt) : LongInt;
Var X, Y : LongInt;
Begin
  X := PmwRdL(P); Y := PmwRdL(P + 4);
  PmwDummy := XwSelectObject(Hps, PmwPen(PmwClr));
  PmwDummy := XwMoveToEx(Hps, PmwCurX, PmwCH - 1 - PmwCurY, 0);
  PmwDummy := XwLineTo(Hps, X, PmwCH - 1 - Y);
  PmwDummy := XwSetPixel(Hps, X, PmwCH - 1 - Y, PmwRgb(PmwClr));
  PmwCurX := X; PmwCurY := Y;
  GpiLine := 1;
End;

{ DRO_FILL 1, DRO_OUTLINE 2, DRO_OUTLINEFILL 3 ; coins inclus ; HR et VR :
  axes des quarts d'ellipse des coins }
Function GpiBox(Hps, Fl, P, HR, VR : LongInt) : LongInt;
Var X1, Y1, X2, Y2, T : LongInt;
Begin
  X1 := PmwCurX; Y1 := PmwCurY; X2 := PmwRdL(P); Y2 := PmwRdL(P + 4);
  If X1 > X2 Then Begin T := X1; X1 := X2; X2 := T; End;
  If Y1 > Y2 Then Begin T := Y1; Y1 := Y2; Y2 := T; End;
  PmwDummy := XwSelectObject(Hps, PmwPen(PmwClr));
  If (Fl And 1) <> 0 Then PmwDummy := XwSelectObject(Hps, PmwBrush(PmwClr))
  Else PmwDummy := XwSelectObject(Hps, PmwNullBr);
  If (HR > 1) And (VR > 1) Then
    PmwDummy := XwRoundRect(Hps, X1, PmwCH - 1 - Y2, X2 + 1, PmwCH - Y1, HR, VR)
  Else PmwDummy := XwRectangle(Hps, X1, PmwCH - 1 - Y2, X2 + 1, PmwCH - Y1);
  GpiBox := 1;
End;

{ GpiDrawBits : en-tete BITMAPINFOHEADER2 (cbFix 16 ou plus, palette
  RGB2) ou BITMAPINFOHEADER 1.x (cbFix 12, palette RGB) ; cible : bords
  droit et haut exclus ; source depuis le bas de l'image }
Function GpiDrawBits(Hps, PBits, Pbmi, N, P, Rop, Fl : LongInt) : LongInt;
Var Cb, Cx, Cy, Bpp, Nc, I, A, X1, Y1, X2, Y2, Sx1, Sy1, Sw, Sh, R : LongInt;
Begin
  GpiDrawBits := 0;
  If (PBits = 0) Or (Pbmi = 0) Or (P = 0) Or (N < 3) Then Exit;
  Cb := PmwRdL(Pbmi);
  If Cb = 12 Then
  Begin
    Cx := PmwRdW(Pbmi + 4); Cy := PmwRdW(Pbmi + 6); Bpp := PmwRdW(Pbmi + 10);
  End
  Else
  Begin
    Cx := PmwRdL(Pbmi + 4); Cy := PmwRdL(Pbmi + 8); Bpp := PmwRdW(Pbmi + 14);
  End;
  FillChar(PmwBmi, 40, 0);
  PmwWrL(LongInt(@PmwBmi), 40); PmwWrL(LongInt(@PmwBmi) + 4, Cx); PmwWrL(LongInt(@PmwBmi) + 8, Cy);
  PmwWrW(LongInt(@PmwBmi) + 12, 1); PmwWrW(LongInt(@PmwBmi) + 14, Bpp);
  Nc := 0;
  If Bpp <= 8 Then Nc := 1 Shl Bpp;
  For I := 0 To Nc - 1 Do
  Begin
    A := LongInt(@PmwBmi) + 40 + I * 4;
    If Cb = 12 Then
    Begin
      PmwWrB(A, PmwRdB(Pbmi + 12 + I * 3)); PmwWrB(A + 1, PmwRdB(Pbmi + 13 + I * 3));
      PmwWrB(A + 2, PmwRdB(Pbmi + 14 + I * 3));
    End
    Else
    Begin
      PmwWrB(A, PmwRdB(Pbmi + Cb + I * 4)); PmwWrB(A + 1, PmwRdB(Pbmi + Cb + I * 4 + 1));
      PmwWrB(A + 2, PmwRdB(Pbmi + Cb + I * 4 + 2));
    End;
    PmwWrB(A + 3, 0);
  End;
  X1 := PmwRdL(P); Y1 := PmwRdL(P + 4); X2 := PmwRdL(P + 8); Y2 := PmwRdL(P + 12);
  Sx1 := PmwRdL(P + 16); Sy1 := PmwRdL(P + 20);
  If N >= 4 Then
  Begin
    Sw := PmwRdL(P + 24) - Sx1; Sh := PmwRdL(P + 28) - Sy1;
  End
  Else
  Begin
    Sw := X2 - X1; Sh := Y2 - Y1;
  End;
  If (X2 <= X1) Or (Y2 <= Y1) Then Exit;
  If Sw <= 0 Then Sw := X2 - X1;
  If Sh <= 0 Then Sh := Y2 - Y1;
  Case Rop And 255 Of
    $33 : R := $00330008;
    $66 : R := $00660046;
    $88 : R := $008800C6;
    $EE : R := $00EE0086;
  Else
    R := $00CC0020;
  End;
  PmwDummy := XwStretchDIBits(Hps, X1, PmwCH - Y2, X2 - X1, Y2 - Y1, Sx1, Sy1, Sw, Sh, PBits,
                           LongInt(@PmwBmi), 0, R);
  GpiDrawBits := 1;
End;

{ --- VIOCALLS : police 8 x 16 (dessinee par GDI dans une image en
  memoire, puis relue point par point) --- }
Function VioGetFont(P, Hvio : LongInt) : LongInt;
Var Sdc, Dc, Bm, Old, Oldf, C, X, Y, B : LongInt;
Begin
  If Not PmwFontOk Then
  Begin
    FillChar(PmwFont, SizeOf(PmwFont), 0);
    Sdc := XwGetDC(0);
    Dc := XwCreateCompatibleDC(Sdc);
    Bm := XwCreateCompatibleBitmap(Sdc, 8, 16);
    PmwDummy := XwReleaseDC(0, Sdc);
    Old := XwSelectObject(Dc, Bm);
    Oldf := XwSelectObject(Dc, PmwFontH);
    PmwDummy := XwSetBkMode(Dc, 2);
    PmwDummy := XwSetTextColor(Dc, $FFFFFF);
    PmwDummy := XwSetBkColor(Dc, 0);
    For C := 0 To 255 Do
    Begin
      PmwWrB(LongInt(@PmwZ2), C);
      PmwDummy := XwPatBlt(Dc, 0, 0, 8, 16, $00000042);
      PmwDummy := XwTextOutA(Dc, 0, PmwFontDy, LongInt(@PmwZ2), 1);
      For Y := 0 To 15 Do
      Begin
        B := 0;
        For X := 0 To 7 Do
          If (XwGetPixel(Dc, X, Y) And $FFFFFF) > $404040 Then B := B Or ($80 Shr X);
        PmwFont[C * 16 + Y] := B;
      End;
    End;
    PmwDummy := XwSelectObject(Dc, Oldf);
    PmwDummy := XwSelectObject(Dc, Old);
    PmwDummy := XwDeleteObject(Bm);
    PmwDummy := XwDeleteDC(Dc);
    PmwFontOk := True;
  End;
  PmwWrW(P + 4, 8); PmwWrW(P + 6, 16);
  PmwWrL(P + 8, LongInt(@PmwFont)); PmwWrW(P + 12, 4096);
  VioGetFont := 0;
End;

{ --- KBDCALLS : etat des touches (fsState : 1 Maj droite, 2 Maj gauche,
  4 Ctrl, 8 Alt, 100h Ctrl gauche, 200h Alt gauche, 400h Ctrl droite,
  800h Alt droite) --- }
Function KbdGetStatus(P, Hkbd : LongInt) : LongInt;
Var S : LongInt;
Begin
  S := 0;
  If XwGetKeyState($A1) < 0 Then S := S Or 1;
  If XwGetKeyState($A0) < 0 Then S := S Or 2;
  If ((S And 3) = 0) And (XwGetKeyState($10) < 0) Then S := S Or 2;
  If XwGetKeyState($11) < 0 Then S := S Or 4;
  If XwGetKeyState($12) < 0 Then S := S Or 8;
  If XwGetKeyState($A2) < 0 Then S := S Or $100;
  If XwGetKeyState($A4) < 0 Then S := S Or $200;
  If XwGetKeyState($A3) < 0 Then S := S Or $400;
  If XwGetKeyState($A5) < 0 Then S := S Or $800;
  PmwWrW(P + 8, S);
  KbdGetStatus := 0;
End;

{ --- DOSCALLS : DATETIME (heures, minutes, secondes, centiemes, jour,
  mois, annee, fuseau, jour de la semaine) --- }
Function DosGetDateTime(P : LongInt) : LongInt;
Var T : Array[0..7] Of LongInt; A : LongInt;
Begin
  XwGetLocalTime(LongInt(@T));
  A := LongInt(@T);
  PmwWrB(P, PmwRdW(A + 8)); PmwWrB(P + 1, PmwRdW(A + 10)); PmwWrB(P + 2, PmwRdW(A + 12));
  PmwWrB(P + 3, PmwRdW(A + 14) Div 10); PmwWrB(P + 4, PmwRdW(A + 6)); PmwWrB(P + 5, PmwRdW(A + 2));
  PmwWrW(P + 6, PmwRdW(A)); PmwWrW(P + 8, 0); PmwWrB(P + 10, PmwRdW(A + 4));
  DosGetDateTime := 0;
End;

{ --- MDM (multimedia d'OS2-0) : MdmPlay joue un son PCM en memoire ; ici
  une image WAV (RIFF) jouee par PlaySoundA (SND_MEMORY, SND_ASYNC) ; un
  nouveau son coupe le precedent, comme MdmPlay --- }
Function MdmPlay(PData, Bytes, Rate, Bits, Ch : LongInt) : LongInt;
Var A, K : LongInt;
Begin
  If Bytes > 65536 Then Bytes := 65536;
  If (PData = 0) Or (Bytes <= 0) Or (Ch < 1) Or (Bits < 8) Then
  Begin
    MdmPlay := 1;
    Exit;
  End;
  PmwWavN := 1 - PmwWavN;
  A := LongInt(@PmwWav[PmwWavN, 0]);
  PmwWrL(A, $46464952); PmwWrL(A + 4, 36 + Bytes); PmwWrL(A + 8, $45564157);
  PmwWrL(A + 12, $20746D66); PmwWrL(A + 16, 16); PmwWrW(A + 20, 1); PmwWrW(A + 22, Ch);
  PmwWrL(A + 24, Rate); PmwWrL(A + 28, Rate * Ch * (Bits Div 8)); PmwWrW(A + 32, Ch * (Bits Div 8));
  PmwWrW(A + 34, Bits); PmwWrL(A + 36, $61746164); PmwWrL(A + 40, Bytes);
  For K := 0 To Bytes - 1 Do PmwWav[PmwWavN, 44 + K] := PmwRdB(PData + K);
  PmwDummy := XwPlaySoundA(A, 0, 1 Or 2 Or 4);
  MdmPlay := 0;
End;


{ ==================================================================== }
{ Manettes de jeu : l'interface de GAMEPAD.DLL d'OS2-0 (GpOpen, GpPoll, }
{ GpInfo, GpRumble...) sous Pasdows 95 et sous Windows                  }
{ ==================================================================== }
{ Le programme appelle les fonctions de GAMEPAD.DLL comme sous OS2-0
  (adresses obtenues par DosLoadModule et DosQueryProcAddr). Ici :

  - sous Pasdows 95 : GAMEPAD.DLL est le pilote des manettes USB du
    systeme (C:\WINDOWS\SYSTEM), charge une fois par le noyau et commun
    a tous les programmes ; LoadLibraryA le donne et ses fonctions sont
    appelees telles quelles (memes structures qu'OS2-0 : etat de 64
    octets, fiche de 512 octets, controleurs et ports USB) ;
  - sous Windows (95 a 11) : les manettes XInput (Xbox 360, Xbox One et
    Series, et les manettes compatibles) par XINPUT1_4.DLL, XINPUT1_3.DLL
    ou XINPUT9_1_0.DLL (chargee a la demande ; vibrations par
    XInputSetState, bouton Xbox par la fonction 100 de XInput 1.3/1.4),
    sinon les manettes et joysticks du pilote de jeu de Windows (WINMM :
    joyGetPosEx, joyGetDevCapsA). Les etats sont convertis dans le format
    de GAMEPAD.DLL : sticks de -32768 a 32767 (haut > 0), gachettes de 0
    a 255, croix en angle (hat) et en boutons ; il n'y a pas de
    controleurs ni de ports USB a montrer (GpHostCount = 0). }

Function XwLoadLibraryA(P : LongInt) : LongInt; stdcall;
  external 'kernel32.dll' name 'LoadLibraryA';
Function XwGetProcAddress(M, P : LongInt) : LongInt; stdcall;
  external 'kernel32.dll' name 'GetProcAddress';
Function XwGetTickCount : LongInt; stdcall;
  external 'kernel32.dll' name 'GetTickCount';
Function XwjoyGetNumDevs : LongInt; stdcall;
  external 'winmm.dll' name 'joyGetNumDevs';
Function XwjoyGetDevCapsA(Id, P, N : LongInt) : LongInt; stdcall;
  external 'winmm.dll' name 'joyGetDevCapsA';
Function XwjoyGetPosEx(Id, P : LongInt) : LongInt; stdcall;
  external 'winmm.dll' name 'joyGetPosEx';

Const
  GpxNFn = 11;
  GpxFnName : Array[0..GpxNFn - 1] Of String[12] = (
    'GpOpen', 'GpClose', 'GpCount', 'GpPoll', 'GpInfo', 'GpRumble', 'GpRaw', 'GpDesc',
    'GpHostCount', 'GpHostInfo', 'GpPortInfo');

Var
  GpxMode, GpxOpenN, GpxDll, GpxXi, GpxXGet, GpxXGetEx, GpxXSet, GpxXCaps : LongInt;
  GpxFn : Array[0..GpxNFn - 1] Of LongInt;
  GpxSrc, GpxJoy, GpxReports, GpxPkt, GpxVibL, GpxVibR : Array[0..3] Of LongInt;
  GpxSt : Array[0..3, 0..15] Of LongInt;
  GpxRawB : Array[0..3, 0..63] Of Byte;
  GpxRawN : Array[0..3] Of LongInt;
  GpxCaps : Array[0..3, 0..103] Of LongInt;   { JOYCAPSA (404 octets) }
  GpxXc : Array[0..7] Of LongInt;             { XINPUT_CAPABILITIES }
  GpxJi : Array[0..12] Of LongInt;            { JOYINFOEX }
  GpxXs : Array[0..3] Of LongInt;             { XINPUT_STATE }

{ appel d'une fonction par son adresse (4 parametres, pile remise en place) }
Function GpxCall(F, P1, P2, P3, P4 : LongInt) : LongInt;
Var R : LongInt;
Begin
  R := -1;
  If F <> 0 Then
    asm
      push ebx
      push esi
      push edi
      mov ebx,esp
      mov eax,P4
      push eax
      mov eax,P3
      push eax
      mov eax,P2
      push eax
      mov eax,P1
      push eax
      mov eax,F
      call eax
      mov esp,ebx
      pop edi
      pop esi
      pop ebx
      mov R,eax
    end;
  GpxCall := R;
End;

{ axe d'un joystick de WINMM -> -32768..32767 }
Function GpxAxis(V, Mn, Mx : LongInt) : LongInt;
Var R : LongInt;
Begin
  If Mx <= Mn Then
  Begin
    GpxAxis := 0;
    Exit;
  End;
  If V < Mn Then V := Mn;
  If V > Mx Then V := Mx;
  R := Mx - Mn;
  V := V - Mn;
  While R > 32767 Do
  Begin
    R := R Shr 1;
    V := V Shr 1;
  End;
  R := (V * 65535) Div R - 32768;
  If R > 32767 Then R := 32767;
  GpxAxis := R;
End;

Function GpxNeg(V : LongInt) : LongInt;
Begin
  If V <= -32767 Then GpxNeg := 32767
  Else If V >= 32767 Then GpxNeg := -32767
  Else GpxNeg := -V;
End;

{ croix (bits de GAMEPAD) -> hat 0 (haut) a 7 (haut-gauche), -1 au repos }
Function GpxHat(B : LongInt) : LongInt;
Var U, D, L, R : Boolean;
Begin
  U := (B And $800) <> 0; D := (B And $1000) <> 0; L := (B And $2000) <> 0; R := (B And $4000) <> 0;
  If U And R Then GpxHat := 1
  Else If D And R Then GpxHat := 3
  Else If D And L Then GpxHat := 5
  Else If U And L Then GpxHat := 7
  Else If U Then GpxHat := 0
  Else If R Then GpxHat := 2
  Else If D Then GpxHat := 4
  Else If L Then GpxHat := 6
  Else GpxHat := -1;
End;

Procedure GpxS16(Var V : LongInt);
Begin
  V := V And $FFFF;
  If V >= $8000 Then V := V - $10000;
End;

{ lecture d'une manette XInput (slot) : False si debranchee }
Function GpxReadXi(I, Slot : LongInt) : Boolean;
Var B, W, F, K : LongInt;
Begin
  GpxReadXi := False;
  For K := 0 To 3 Do GpxXs[K] := 0;
  If GpxXGetEx <> 0 Then F := GpxXGetEx Else F := GpxXGet;
  If GpxCall(F, Slot, LongInt(@GpxXs), 0, 0) <> 0 Then Exit;
  W := GpxXs[1] And $FFFF;
  B := 0;
  If (W And $1000) <> 0 Then B := B Or 1;        { A }
  If (W And $2000) <> 0 Then B := B Or 2;        { B }
  If (W And $4000) <> 0 Then B := B Or 4;        { X }
  If (W And $8000) <> 0 Then B := B Or 8;        { Y }
  If (W And $100) <> 0 Then B := B Or $10;       { LB }
  If (W And $200) <> 0 Then B := B Or $20;       { RB }
  If (W And $20) <> 0 Then B := B Or $40;        { Back : View }
  If (W And $10) <> 0 Then B := B Or $80;        { Start : Menu }
  If (W And $40) <> 0 Then B := B Or $100;       { clic du stick gauche }
  If (W And $80) <> 0 Then B := B Or $200;       { clic du stick droit }
  If (W And $400) <> 0 Then B := B Or $400;      { Xbox (XInputGetStateEx) }
  If (W And 1) <> 0 Then B := B Or $800;
  If (W And 2) <> 0 Then B := B Or $1000;
  If (W And 4) <> 0 Then B := B Or $2000;
  If (W And 8) <> 0 Then B := B Or $4000;
  GpxSt[I, 0] := 1;
  GpxSt[I, 1] := B;
  GpxSt[I, 6] := (GpxXs[1] Shr 16) And 255;
  GpxSt[I, 7] := (GpxXs[1] Shr 24) And 255;
  GpxSt[I, 2] := GpxXs[2]; GpxS16(GpxSt[I, 2]);
  GpxSt[I, 3] := GpxXs[2] Shr 16; GpxS16(GpxSt[I, 3]);
  GpxSt[I, 4] := GpxXs[3]; GpxS16(GpxSt[I, 4]);
  GpxSt[I, 5] := GpxXs[3] Shr 16; GpxS16(GpxSt[I, 5]);
  If GpxXs[0] <> GpxPkt[I] Then
  Begin
    GpxPkt[I] := GpxXs[0];
    Inc(GpxReports[I]);
    For K := 0 To 15 Do GpxRawB[I, K] := PmwRdB(LongInt(@GpxXs) + K);
    GpxRawN[I] := 16;
  End;
  GpxReadXi := True;
End;

{ lecture d'un joystick du pilote de jeu de Windows : False si absent }
Function GpxReadJoy(I, Id : LongInt) : Boolean;
Var B, K, P, NA, Bt : LongInt; Chg : Boolean;
Begin
  GpxReadJoy := False;
  For K := 0 To 12 Do GpxJi[K] := 0;
  GpxJi[0] := 52; GpxJi[1] := $FF;              { JOY_RETURNALL }
  If XwjoyGetPosEx(Id, LongInt(@GpxJi)) <> 0 Then Exit;
  NA := GpxCaps[I, 26];                          { wNumAxes }
  GpxSt[I, 0] := 1;
  GpxSt[I, 2] := GpxAxis(GpxJi[2], GpxCaps[I, 9], GpxCaps[I, 10]);
  GpxSt[I, 3] := GpxNeg(GpxAxis(GpxJi[3], GpxCaps[I, 11], GpxCaps[I, 12]));
  If NA >= 5 Then
  Begin
    { U et R : stick droit ; Z : gachettes (Xbox : gauche +, droite -) }
    GpxSt[I, 4] := GpxAxis(GpxJi[6], GpxCaps[I, 20], GpxCaps[I, 21]);
    GpxSt[I, 5] := GpxNeg(GpxAxis(GpxJi[5], GpxCaps[I, 18], GpxCaps[I, 19]));
    K := GpxAxis(GpxJi[4], GpxCaps[I, 13], GpxCaps[I, 14]);
    If K > 0 Then GpxSt[I, 6] := K Div 128 Else GpxSt[I, 6] := 0;
    If K < 0 Then GpxSt[I, 7] := (-K) Div 128 Else GpxSt[I, 7] := 0;
    If GpxSt[I, 6] > 255 Then GpxSt[I, 6] := 255;
    If GpxSt[I, 7] > 255 Then GpxSt[I, 7] := 255;
  End
  Else If NA >= 4 Then
  Begin
    GpxSt[I, 4] := GpxAxis(GpxJi[4], GpxCaps[I, 13], GpxCaps[I, 14]);
    GpxSt[I, 5] := GpxNeg(GpxAxis(GpxJi[5], GpxCaps[I, 18], GpxCaps[I, 19]));
    GpxSt[I, 6] := 0; GpxSt[I, 7] := 0;
  End
  Else
  Begin
    GpxSt[I, 4] := 0; GpxSt[I, 5] := 0;
    If NA >= 3 Then GpxSt[I, 6] := (GpxAxis(GpxJi[4], GpxCaps[I, 13], GpxCaps[I, 14]) + 32768) Div 257
    Else GpxSt[I, 6] := 0;
    GpxSt[I, 7] := 0;
  End;
  { boutons 1 a 11 -> bits 0 a 10, 12 a 27 -> bits 16 a 31 (comme HID) }
  Bt := GpxJi[8];
  B := Bt And $7FF;
  B := B Or ((Bt Shr 11) And $FFFF) Shl 16;
  { chapeau (centiemes de degre, 65535 au repos) -> croix }
  P := GpxJi[10] And $FFFF;
  If P <> $FFFF Then
  Begin
    K := ((P + 2250) Div 4500) Mod 8;
    Case K Of
      0 : B := B Or $800;
      1 : B := B Or $800 Or $4000;
      2 : B := B Or $4000;
      3 : B := B Or $1000 Or $4000;
      4 : B := B Or $1000;
      5 : B := B Or $1000 Or $2000;
      6 : B := B Or $2000;
      7 : B := B Or $800 Or $2000;
    End;
  End;
  GpxSt[I, 1] := B;
  Chg := False;
  For K := 0 To 51 Do
    If GpxRawB[I, K] <> PmwRdB(LongInt(@GpxJi) + K) Then Chg := True;
  If Chg Or (GpxRawN[I] = 0) Then
  Begin
    Inc(GpxReports[I]);
    For K := 0 To 51 Do GpxRawB[I, K] := PmwRdB(LongInt(@GpxJi) + K);
    GpxRawN[I] := 52;
  End;
  GpxReadJoy := True;
End;

{ manettes de Windows : XInput d'abord (slots 0 a 3), sinon les joysticks
  du pilote de jeu (identifiants 0 a 15) }
Procedure GpxScan;
Var I, K, N, Id : LongInt; AnyXi : Boolean;
Begin
  AnyXi := False;
  If GpxXGet <> 0 Then
    For I := 0 To 3 Do
      If GpxCall(GpxXGet, I, LongInt(@GpxXs), 0, 0) = 0 Then AnyXi := True;
  For I := 0 To 3 Do
  Begin
    GpxSrc[I] := 0; GpxJoy[I] := -1;
  End;
  If AnyXi Then
  Begin
    For I := 0 To 3 Do
    Begin
      GpxSrc[I] := 1; GpxJoy[I] := I;
    End;
    Exit;
  End;
  N := XwjoyGetNumDevs;
  If N > 16 Then N := 16;
  I := 0;
  For Id := 0 To N - 1 Do
    If I < 4 Then
    Begin
      For K := 0 To 103 Do GpxCaps[I, K] := 0;
      If XwjoyGetDevCapsA(Id, LongInt(@GpxCaps[I, 0]), 404) = 0 Then
      Begin
        For K := 0 To 12 Do GpxJi[K] := 0;
        GpxJi[0] := 52; GpxJi[1] := $FF;
        If XwjoyGetPosEx(Id, LongInt(@GpxJi)) = 0 Then
        Begin
          GpxSrc[I] := 2; GpxJoy[I] := Id;
          Inc(I);
        End;
      End;
    End;
End;

Function GpxPutS(A, Max : LongInt; S : String) : LongInt;
Var K : LongInt;
Begin
  If Length(S) > Max - 1 Then S := Copy(S, 1, Max - 1);
  For K := 1 To Length(S) Do PmwWrB(A + K - 1, Ord(S[K]));
  PmwWrB(A + Length(S), 0);
  GpxPutS := A;
End;

Function GpOpenX : LongInt; stdcall;
Var K, N : LongInt;
Begin
  If GpxMode <> 0 Then
  Begin
    Inc(GpxOpenN);
    If GpxMode = 1 Then GpOpenX := GpxCall(GpxFn[0], 0, 0, 0, 0)
    Else
    Begin
      GpxScan;
      N := 0;
      For K := 0 To 3 Do
        If GpxSrc[K] <> 0 Then Inc(N);
      GpOpenX := N;
    End;
    Exit;
  End;
  GpOpenX := -1;
  PmwDetect;
  For K := 0 To 3 Do
  Begin
    GpxReports[K] := 0; GpxPkt[K] := -1; GpxRawN[K] := 0; GpxVibL[K] := 0; GpxVibR[K] := 0;
  End;
  { Pasdows 95 : le pilote des manettes USB du systeme }
  If PmwOem <> 0 Then
  Begin
    GpxDll := XwLoadLibraryA(PmwPutZ(LongInt(@PmwZ), 'GAMEPAD.DLL'));
    If GpxDll <> 0 Then
    Begin
      For K := 0 To GpxNFn - 1 Do
        GpxFn[K] := XwGetProcAddress(GpxDll, PmwPutZ(LongInt(@PmwZ), GpxFnName[K]));
      If (GpxFn[0] <> 0) And (GpxFn[3] <> 0) Then
      Begin
        N := GpxCall(GpxFn[0], 0, 0, 0, 0);
        If N >= 0 Then
        Begin
          GpxMode := 1;
          GpxOpenN := 1;
          GpOpenX := N;
          Exit;
        End;
      End;
    End;
  End;
  { Windows : XInput, sinon le pilote de jeu (WINMM) }
  GpxXi := XwLoadLibraryA(PmwPutZ(LongInt(@PmwZ), 'xinput1_4.dll'));
  If GpxXi = 0 Then GpxXi := XwLoadLibraryA(PmwPutZ(LongInt(@PmwZ), 'xinput1_3.dll'));
  If GpxXi = 0 Then GpxXi := XwLoadLibraryA(PmwPutZ(LongInt(@PmwZ), 'xinput9_1_0.dll'));
  GpxXGet := 0; GpxXGetEx := 0; GpxXSet := 0; GpxXCaps := 0;
  If GpxXi <> 0 Then
  Begin
    GpxXGet := XwGetProcAddress(GpxXi, PmwPutZ(LongInt(@PmwZ), 'XInputGetState'));
    GpxXSet := XwGetProcAddress(GpxXi, PmwPutZ(LongInt(@PmwZ), 'XInputSetState'));
    GpxXCaps := XwGetProcAddress(GpxXi, PmwPutZ(LongInt(@PmwZ), 'XInputGetCapabilities'));
    { XInputGetStateEx (ordinal 100) : donne aussi le bouton Xbox }
    GpxXGetEx := XwGetProcAddress(GpxXi, 100);
  End;
  GpxMode := 2;
  GpxOpenN := 1;
  GpxScan;
  N := 0;
  For K := 0 To 3 Do
    If GpxSrc[K] <> 0 Then Inc(N);
  GpOpenX := N;
End;

Function GpRumbleX(I, L, R : LongInt) : LongInt; stdcall; Forward;

Function GpCloseX : LongInt; stdcall;
Var K : LongInt;
Begin
  GpCloseX := 0;
  If GpxMode = 1 Then GpCloseX := GpxCall(GpxFn[1], 0, 0, 0, 0)
  Else If GpxMode = 2 Then
    For K := 0 To 3 Do
      If (GpxSrc[K] = 1) And ((GpxVibL[K] <> 0) Or (GpxVibR[K] <> 0)) Then PmwDummy := GpRumbleX(K, 0, 0);
  If GpxOpenN > 0 Then Dec(GpxOpenN);
End;

Function GpCountX : LongInt; stdcall;
Var K, N : LongInt;
Begin
  If GpxMode = 1 Then
  Begin
    GpCountX := GpxCall(GpxFn[2], 0, 0, 0, 0);
    Exit;
  End;
  N := 0;
  For K := 0 To 3 Do
    If GpxSrc[K] <> 0 Then N := K + 1;
  GpCountX := N;
End;

Function GpPollX(I, PSt : LongInt) : LongInt; stdcall;
Var K : LongInt; Ok : Boolean;
Begin
  If GpxMode = 1 Then
  Begin
    GpPollX := GpxCall(GpxFn[3], I, PSt, 0, 0);
    Exit;
  End;
  If (I < 0) Or (I > 3) Then
  Begin
    GpPollX := 87;
    Exit;
  End;
  { un joystick branche apres l'ouverture : nouvel inventaire (2 s) }
  If (GpxSrc[I] = 0) And (GpxMode = 2) And (I = 0) And ((XwGetTickCount And 2047) < 40) Then GpxScan;
  Ok := False;
  If GpxSrc[I] = 1 Then Ok := GpxReadXi(I, GpxJoy[I])
  Else If GpxSrc[I] = 2 Then Ok := GpxReadJoy(I, GpxJoy[I]);
  If Not Ok Then
  Begin
    For K := 0 To 15 Do GpxSt[I, K] := 0;
    GpxSt[I, 10] := -1;
    If PSt <> 0 Then
      For K := 0 To 15 Do PmwWrL(PSt + K * 4, GpxSt[I, K]);
    GpPollX := 1;
    Exit;
  End;
  GpxSt[I, 8] := GpxReports[I];
  GpxSt[I, 9] := XwGetTickCount Div 10;
  GpxSt[I, 10] := GpxHat(GpxSt[I, 1]);
  If PSt <> 0 Then
    For K := 0 To 15 Do PmwWrL(PSt + K * 4, GpxSt[I, K]);
  GpPollX := 0;
End;

Function GpInfoX(I, P : LongInt) : LongInt; stdcall;
Var K, Typ, Sub, Fl : LongInt; S : String;
Begin
  If GpxMode = 1 Then
  Begin
    GpInfoX := GpxCall(GpxFn[4], I, P, 0, 0);
    Exit;
  End;
  If (I < 0) Or (I > 3) Or (GpxSrc[I] = 0) Then
  Begin
    GpInfoX := 87;
    Exit;
  End;
  If P = 0 Then
  Begin
    GpInfoX := 0;
    Exit;
  End;
  For K := 0 To 127 Do PmwWrL(P + K * 4, 0);
  PmwWrL(P + 16, -1);
  If GpxSrc[I] = 1 Then
  Begin
    { XInput : pas d'identifiants USB ; type et sous-type de la manette }
    For K := 0 To 7 Do GpxXc[K] := 0;
    Typ := 1; Sub := 1; Fl := 0;
    If GpxCall(GpxXCaps, GpxJoy[I], 0, LongInt(@GpxXc), 0) = 0 Then
    Begin
      Typ := GpxXc[0] And 255; Sub := (GpxXc[0] Shr 8) And 255; Fl := (GpxXc[0] Shr 16) And $FFFF;
    End;
    PmwWrL(P + 8, 1);
    PmwWrL(P + 56, 15); PmwWrL(P + 60, 6); PmwWrL(P + 64, 1); PmwWrL(P + 68, 16);
    Case Sub Of
      2 : S := 'Volant XInput';
      3 : S := 'Stick arcade XInput';
      4 : S := 'Manche de vol XInput';
      5 : S := 'Tapis de danse XInput';
      6, 7 : S := 'Guitare XInput';
      8 : S := 'Batterie XInput';
    Else
      S := 'Manette XInput (Xbox)';
    End;
    S := S + ' ' + Chr(49 + GpxJoy[I]);
    If (Fl And 4) <> 0 Then S := S + ' (sans fil)';
    PmwDummy := GpxPutS(P + 192, 64, S);
    PmwDummy := GpxPutS(P + 320, 64, 'XInput (Windows)');
    PmwDummy := GpxPutS(P + 384, 64, 'XInput de Windows');
  End
  Else
  Begin
    PmwWrL(P, GpxCaps[I, 0] And $FFFF);
    PmwWrL(P + 4, (GpxCaps[I, 0] Shr 16) And $FFFF);
    PmwWrL(P + 8, 3);
    PmwWrL(P + 56, GpxCaps[I, 15]);
    PmwWrL(P + 60, GpxCaps[I, 26]);
    PmwWrL(P + 64, 0);
    PmwWrL(P + 68, 52);
    S := '';
    K := 0;
    While (K < 31) And (PmwRdB(LongInt(@GpxCaps[I, 1]) + K) <> 0) Do
    Begin
      S := S + Chr(PmwRdB(LongInt(@GpxCaps[I, 1]) + K));
      Inc(K);
    End;
    If S = '' Then S := 'Joystick ' + Chr(49 + GpxJoy[I]);
    PmwDummy := GpxPutS(P + 192, 64, S);
    PmwDummy := GpxPutS(P + 320, 64, 'Pilote de jeu de Windows (WINMM)');
    PmwDummy := GpxPutS(P + 384, 64, 'Pilote de jeu de Windows');
  End;
  GpInfoX := 0;
End;

Function GpRumbleX(I, L, R : LongInt) : LongInt; stdcall;
Var V : Array[0..0] Of LongInt;
Begin
  If GpxMode = 1 Then
  Begin
    GpRumbleX := GpxCall(GpxFn[5], I, L, R, 0);
    Exit;
  End;
  GpRumbleX := 50;
  If (I < 0) Or (I > 3) Or (GpxSrc[I] <> 1) Or (GpxXSet = 0) Then Exit;
  If L < 0 Then L := 0;
  If L > 255 Then L := 255;
  If R < 0 Then R := 0;
  If R > 255 Then R := 255;
  V[0] := (L * 257) Or ((R * 257) Shl 16);
  GpxVibL[I] := L; GpxVibR[I] := R;
  PmwDummy := GpxCall(GpxXSet, GpxJoy[I], LongInt(@V), 0, 0);
  GpRumbleX := 0;
End;

Function GpRawX(I, P, N : LongInt) : LongInt; stdcall;
Var K : LongInt;
Begin
  If GpxMode = 1 Then
  Begin
    GpRawX := GpxCall(GpxFn[6], I, P, N, 0);
    Exit;
  End;
  GpRawX := 0;
  If (I < 0) Or (I > 3) Or (P = 0) Or (GpxSrc[I] = 0) Then Exit;
  If N > GpxRawN[I] Then N := GpxRawN[I];
  If N < 0 Then N := 0;
  For K := 0 To N - 1 Do PmwWrB(P + K, GpxRawB[I, K]);
  GpRawX := N;
End;

Function GpDescX(I, P, N : LongInt) : LongInt; stdcall;
Begin
  If (GpxMode = 1) And (GpxFn[7] <> 0) Then GpDescX := GpxCall(GpxFn[7], I, P, N, 0)
  Else GpDescX := 0;
End;

Function GpHostCountX : LongInt; stdcall;
Begin
  If (GpxMode = 1) And (GpxFn[8] <> 0) Then GpHostCountX := GpxCall(GpxFn[8], 0, 0, 0, 0)
  Else GpHostCountX := 0;
End;

Function GpHostInfoX(I, P : LongInt) : LongInt; stdcall;
Begin
  If (GpxMode = 1) And (GpxFn[9] <> 0) Then GpHostInfoX := GpxCall(GpxFn[9], I, P, 0, 0)
  Else GpHostInfoX := 87;
End;

Function GpPortInfoX(H, Pt, P : LongInt) : LongInt; stdcall;
Begin
  If (GpxMode = 1) And (GpxFn[10] <> 0) Then GpPortInfoX := GpxCall(GpxFn[10], H, Pt, P, 0)
  Else GpPortInfoX := 87;
End;

{ adresse d'une fonction de la couche des manettes (DosQueryProcAddr) }
Function GpxProc(S : String) : LongInt;
Var K : LongInt;
Begin
  GpxProc := 0;
  For K := 1 To Length(S) Do S[K] := UpCase(S[K]);
  If S = 'GPOPEN' Then GpxProc := LongInt(@GpOpenX)
  Else If S = 'GPCLOSE' Then GpxProc := LongInt(@GpCloseX)
  Else If S = 'GPCOUNT' Then GpxProc := LongInt(@GpCountX)
  Else If S = 'GPPOLL' Then GpxProc := LongInt(@GpPollX)
  Else If S = 'GPINFO' Then GpxProc := LongInt(@GpInfoX)
  Else If S = 'GPRUMBLE' Then GpxProc := LongInt(@GpRumbleX)
  Else If S = 'GPRAW' Then GpxProc := LongInt(@GpRawX)
  Else If S = 'GPDESC' Then GpxProc := LongInt(@GpDescX)
  Else If S = 'GPHOSTCOUNT' Then GpxProc := LongInt(@GpHostCountX)
  Else If S = 'GPHOSTINFO' Then GpxProc := LongInt(@GpHostInfoX)
  Else If S = 'GPPORTINFO' Then GpxProc := LongInt(@GpPortInfoX);
End;

{ Windows ou Pasdows : comment les manettes sont lues (texte pour
  l'utilisateur) }
Function GpxSource : String;
Begin
  If GpxMode = 1 Then GpxSource := 'GAMEPAD.DLL (pilote USB de Pasdows 95)'
  Else If (GpxMode = 2) And (GpxXGet <> 0) Then GpxSource := 'XInput et pilote de jeu de Windows'
  Else If GpxMode = 2 Then GpxSource := 'pilote de jeu de Windows (WINMM)'
  Else GpxSource := '';
End;

{ ==================================================================== }
{ Manette de jeu sous Windows : GAMEPAD par la couche des manettes,      }
{ chemin du rapport et option du BIOS (Pasdows 95)                      }
{ ==================================================================== }

Procedure XwOutputDebugStringA(P : LongInt); stdcall;
  external 'kernel32.dll' name 'OutputDebugStringA';
Function XwRegCreateKeyExA(K, Sub, Res, Cls, Opt, Sam, Sec, PRes, PDisp : LongInt) : LongInt; stdcall;
  external 'advapi32.dll' name 'RegCreateKeyExA';
Function XwRegSetValueExA(K, Name, Res, Typ, Data, Len : LongInt) : LongInt; stdcall;
  external 'advapi32.dll' name 'RegSetValueExA';

{ DosLoadModule : GAMEPAD seulement (module 2) }
Function DosLoadModule(PObj, CbObj, PName, PHmod : LongInt) : LongInt;
Var S : String; K, H : LongInt;
Begin
  S := PmwStr(PName, -1);
  For K := 1 To Length(S) Do S[K] := UpCase(S[K]);
  H := 0;
  If S = 'GAMEPAD' Then H := 2;
  If PHmod <> 0 Then PmwWrL(PHmod, H);
  If H = 0 Then DosLoadModule := 2 Else DosLoadModule := 0;
End;

Function DosQueryProcAddr(H, Ord, PName, PPfn : LongInt) : LongInt;
Var A : LongInt;
Begin
  A := 0;
  If H = 2 Then A := GpxProc(PmwStr(PName, -1));
  If PPfn <> 0 Then PmwWrL(PPfn, A);
  If A = 0 Then DosQueryProcAddr := 182 Else DosQueryProcAddr := 0;
End;

{ rapport : C:\MANETTE.TXT sous Pasdows 95 ; sous Windows, la racine de
  C: n'est pas ouverte en ecriture : dossier de l'utilisateur }
Function MnxRptPath : String;
Var N : LongInt; S : String;
Begin
  If PmwOem = 1 Then
  Begin
    MnxRptPath := 'C:\MANETTE.TXT';
    Exit;
  End;
  N := XwGetEnvironmentVariableA(PmwPutZ(LongInt(@PmwZ2), 'USERPROFILE'), LongInt(@PmwEnv), 259);
  S := '';
  If (N > 0) And (N < 200) Then S := PmwStr(LongInt(@PmwEnv), N);
  If S = '' Then MnxRptPath := 'MANETTE.TXT'
  Else MnxRptPath := S + '\MANETTE.TXT';
End;

{ HKLM\Software\Pasdows\Manette, PrendreBIOS (DWORD) : GAMEPAD.DLL prend
  aussi les controleurs USB que le BIOS garde (clavier et souris USB du
  BIOS : ils ne marchent plus qu'avec un pilote de Pasdows) }
Function MnxBiosGet : Boolean;
Var K, T, N, V : LongInt;
Begin
  MnxBiosGet := False;
  K := 0;
  If XwRegOpenKeyExA(LongInt($80000002), PmwPutZ(LongInt(@PmwZ), 'Software\Pasdows\Manette'),
                     0, $20019, LongInt(@K)) <> 0 Then Exit;
  V := 0; N := 4; T := 0;
  If XwRegQueryValueExA(K, PmwPutZ(LongInt(@PmwZ), 'PrendreBIOS'), 0, LongInt(@T), LongInt(@V),
                        LongInt(@N)) = 0 Then MnxBiosGet := V <> 0;
  PmwDummy := XwRegCloseKey(K);
End;

Procedure MnxBiosSet(B : Boolean);
Var K, D, V : LongInt;
Begin
  K := 0; D := 0;
  If XwRegCreateKeyExA(LongInt($80000002), PmwPutZ(LongInt(@PmwZ), 'Software\Pasdows\Manette'),
                       0, 0, 0, $F003F, 0, LongInt(@K), LongInt(@D)) <> 0 Then Exit;
  V := Ord(B);
  PmwDummy := XwRegSetValueExA(K, PmwPutZ(LongInt(@PmwZ), 'PrendreBIOS'), 0, 4, LongInt(@V), 4);
  PmwDummy := XwRegCloseKey(K);
End;

{ sortie console de /? et de /TEST /CON : le programme est une application
  fenetree (pas de console a lui) ; sous Windows, il s'attache a la console
  de l'invite qui l'a lance (AttachConsole), sinon il en ouvre une ; sous
  Pasdows 95, AllocConsole donne la console de l'Invite DOS ou une fenetre }
Function XwAllocConsole : LongInt; stdcall;
  external 'kernel32.dll' name 'AllocConsole';
Function XwGetStdHandle(N : LongInt) : LongInt; stdcall;
  external 'kernel32.dll' name 'GetStdHandle';
Function XwWriteFile(H, P, N, PW, Ov : LongInt) : LongInt; stdcall;
  external 'kernel32.dll' name 'WriteFile';

Var
  MnxConH : LongInt;
  MnxConNew : Boolean;   { console ouverte par nous (lance hors invite) }

Procedure MnxCon(S : String);
Var K, F, W : LongInt; B : Array[0..259] Of Byte;
Begin
  If MnxConH = 0 Then
  Begin
    K := XwGetModuleHandleA(PmwPutZ(LongInt(@PmwZ), 'KERNEL32.DLL'));
    F := 0;
    If K <> 0 Then
      F := XwGetProcAddress(K, PmwPutZ(LongInt(@PmwZ), 'AttachConsole'));
    If (F = 0) Or (GpxCall(F, -1, 0, 0, 0) = 0) Then
    Begin
      XwAllocConsole;
      MnxConNew := F <> 0;
    End;
    MnxConH := XwGetStdHandle(-11);
    If MnxConH = 0 Then MnxConH := -1;
  End;
  If MnxConH = -1 Then Exit;
  For K := 1 To Length(S) Do B[K - 1] := Ord(S[K]);
  B[Length(S)] := 13; B[Length(S) + 1] := 10;
  W := 0;
  XwWriteFile(MnxConH, LongInt(@B), Length(S) + 2, LongInt(@W), 0);
End;


Var
  Dummy, Hab, Hmq, MainFr, MainCl, MenuH, PaintH : LongInt;
  Qmsg : Array[0..7] Of LongInt;
  ZBuf, ZBuf2 : Array[0..299] Of Byte;
  BigBuf : Array[0..3071] Of Byte;
  BigLen : LongInt;
  MnTpl : Array[0..2047] Of Byte;
  MnLen, MnCnt, MnSubHdr, MnSubOuter : LongInt;
  Font : Array[0..4095] Of Byte;
  FontH : LongInt;

  { image en memoire (8 bits par point, palette des 16 couleurs du VGA) }
  Fb, Prev : Array[0..BW * BH - 1] Of Byte;
  Bmi : Array[0..16 + 256 * 4 - 1] Of Byte;
  PrevOk : Boolean;

  { GAMEPAD.DLL }
  DllH, DllState, OpenRc : LongInt;   { DllState : 0 absente, 1 incomplete, 2 prete }
  FnOpen, FnClose, FnCount, FnPoll, FnInfo, FnRumble, FnRaw, FnDesc : LongInt;
  FnHostCount, FnHostInfo, FnPortInfo : LongInt;
  DllMissing : String[40];

  { etat des manettes }
  NPads, CurPad, View, TopLine, NLines : LongInt;
  St : Array[0..3, 0..15] Of LongInt;          { TGpState de chaque manette }
  PollRc : Array[0..3] Of LongInt;
  LastSt : Array[0..15] Of LongInt;
  Info : Array[0..127] Of LongInt;             { TGpInfo de la manette choisie }
  InfoRc : LongInt;
  Raw : Array[0..1023] Of Byte;
  RawLen : LongInt;
  Desc : Array[0..4095] Of Byte;
  DescLen : LongInt;
  HostBuf, PortBuf : Array[0..31] Of LongInt;
  Lines : Array[0..MaxLines - 1] Of String[90];
  AutoOn, Dirty, TimerOn : Boolean;
  InDlg : LongInt;
  RateT0, RateN0, Rate, LastInfoT, LastMask, NextDraw : LongInt;
  DrawPending : Boolean;
  TestEnv : Boolean;
  VibL, VibR, VibRc : LongInt;

  { boite des vibrations }
  VibFr, VibCl, VibEnd, VibSel, VibDrag, PatStep, PatLeft, VibBtnTest : LongInt;
  VibReg : Boolean;

{ ==================================================================== }
{ Utilitaires                                                           }
{ ==================================================================== }

Procedure PutZ(A : LongInt; S : String);
Var K : LongInt; P : PBytes;
Begin
  P := Pointer(A);
  For K := 1 To Length(S) Do P^[K - 1] := Ord(S[K]);
  P^[Length(S)] := 0;
End;

Function Z(S : String) : LongInt;
Begin
  PutZ(LongInt(@ZBuf), S);
  Z := LongInt(@ZBuf);
End;

Function Z2(S : String) : LongInt;
Begin
  PutZ(LongInt(@ZBuf2), S);
  Z2 := LongInt(@ZBuf2);
End;

{ chaine ASCIIZ a l'adresse A (au plus N caracteres) }
Function ZStr(A, N : LongInt) : String;
Var S : String; P : PBytes; K : LongInt;
Begin
  S := '';
  P := Pointer(A);
  K := 0;
  While (K < N) And (K < 250) And (P^[K] <> 0) Do
  Begin
    If P^[K] >= 32 Then S := S + Chr(P^[K]) Else S := S + '.';
    Inc(K);
  End;
  ZStr := S;
End;

Procedure BigAdd(S : String);
Var K : LongInt;
Begin
  For K := 1 To Length(S) Do
    If BigLen < SizeOf(BigBuf) - 2 Then
    Begin
      BigBuf[BigLen] := Ord(S[K]);
      Inc(BigLen);
    End;
  BigBuf[BigLen] := 0;
End;

Procedure S16(P : PBytes; O, V : LongInt);
Begin
  P^[O] := V And 255; P^[O + 1] := (V Shr 8) And 255;
End;

Procedure WrL(A, V : LongInt);
Begin
  PLong(A)^ := V;
End;

Function RdL(A : LongInt) : LongInt;
Begin
  RdL := PLong(A)^;
End;

Function IStr(N : LongInt) : String;
Var S : String;
Begin
  Str(N, S);
  IStr := S;
End;

Function LPad(S : String; N : Integer) : String;
Begin
  While Length(S) < N Do S := ' ' + S;
  LPad := S;
End;

Function RPad(S : String; N : Integer) : String;
Begin
  While Length(S) < N Do S := S + ' ';
  RPad := S;
End;

Function HexN(V, N : LongInt) : String;
Const Dg : String[16] = '0123456789ABCDEF';
Var S : String; K : LongInt;
Begin
  S := '';
  For K := N - 1 DownTo 0 Do S := S + Dg[((V Shr (K * 4)) And 15) + 1];
  HexN := S;
End;

Function Hex2(V : LongInt) : String;
Begin
  Hex2 := HexN(V, 2);
End;

Function Hex4(V : LongInt) : String;
Begin
  Hex4 := HexN(V, 4);
End;

Function Hex8(V : LongInt) : String;
Begin
  Hex8 := HexN(V, 8);
End;

{ version BCD (0200h -> 2.00) }
Function Bcd(V : LongInt) : String;
Var S : String;
Begin
  S := HexN((V Shr 8) And 255, 2);
  If S[1] = '0' Then S := Copy(S, 2, 1);
  Bcd := S + '.' + HexN(V And 255, 2);
End;

Function MsNow : LongInt;
Var T : LongInt;
Begin
  T := 0;
  Dummy := DosQuerySysInfo(14, 14, LongInt(@T), 4);
  MsNow := T;
End;

Function OuiNon(B : Boolean) : String;
Begin
  If B Then OuiNon := 'oui' Else OuiNon := 'non';
End;

{ mode /TEST : OutputDebugStringA (journal du noyau sur COM1 sous
  Pasdows 95, debogueur sous Windows) }
Procedure ComOut(S : String);
Begin
  XwOutputDebugStringA(PmwPutZ(LongInt(@PmwZ2), S + Chr(13) + Chr(10)));
End;

{ ==================================================================== }
{ GAMEPAD.DLL (chargee a la demande)                                     }
{ ==================================================================== }

{ appel d'une exportation de la DLL : 3 parametres au plus (les
  parametres en trop ne sont pas lus ; la pile est remise par ESP) }
Function GpCall(F, P1, P2, P3 : LongInt) : LongInt;
Var R : LongInt;
Begin
  R := -1;
  If F <> 0 Then
    asm
      push ebx
      push esi
      push edi
      mov ebx,esp
      mov eax,P3
      push eax
      mov eax,P2
      push eax
      mov eax,P1
      push eax
      mov eax,F
      call eax
      mov esp,ebx
      pop edi
      pop esi
      pop ebx
      mov R,eax
    end;
  GpCall := R;
End;

Function GetFn(N : String) : LongInt;
Var F : LongInt;
Begin
  F := 0;
  If DosQueryProcAddr(DllH, 0, Z(N), LongInt(@F)) <> 0 Then F := 0;
  If (F = 0) And (DllMissing = '') Then DllMissing := N;
  GetFn := F;
End;

Procedure LoadDll;
Var Fail : Array[0..63] Of Byte;
Begin
  DllState := 0; DllH := 0; DllMissing := ''; OpenRc := 0;
  FnOpen := 0; FnClose := 0; FnCount := 0; FnPoll := 0; FnInfo := 0; FnRumble := 0;
  FnRaw := 0; FnDesc := 0; FnHostCount := 0; FnHostInfo := 0; FnPortInfo := 0;
  If DosLoadModule(LongInt(@Fail), 64, Z('GAMEPAD'), LongInt(@DllH)) <> 0 Then
  Begin
    DllH := 0;
    Exit;
  End;
  FnOpen := GetFn('GpOpen');
  FnClose := GetFn('GpClose');
  FnCount := GetFn('GpCount');
  FnPoll := GetFn('GpPoll');
  FnInfo := GetFn('GpInfo');
  FnRumble := GetFn('GpRumble');
  FnRaw := GetFn('GpRaw');
  FnDesc := GetFn('GpDesc');
  FnHostCount := GetFn('GpHostCount');
  FnHostInfo := GetFn('GpHostInfo');
  FnPortInfo := GetFn('GpPortInfo');
  If (FnOpen = 0) Or (FnPoll = 0) Or (FnInfo = 0) Or (FnCount = 0) Then DllState := 1
  Else DllState := 2;
End;

Function DllReady : Boolean;
Begin
  DllReady := (DllState = 2) And (OpenRc >= 0);
End;

Procedure GpStart;
Begin
  OpenRc := 0;
  If DllState = 2 Then OpenRc := GpCall(FnOpen, 0, 0, 0);
End;

Procedure GpStop;
Begin
  If (DllState = 2) And (OpenRc >= 0) Then Dummy := GpCall(FnClose, 0, 0, 0);
End;

Function Connected(P : LongInt) : Boolean;
Begin
  Connected := DllReady And (PollRc[P] = 0) And (St[P][0] <> 0);
End;

{ lit l'etat des manettes connues du pilote et de la manette choisie
  (GpPoll sert aussi les controleurs : la manette 1 est toujours lue, ce
  qui suffit a voir une nouvelle manette branchee) }
Procedure PollAll;
Var P : LongInt;
Begin
  For P := 0 To 3 Do
  Begin
    FillChar(St[P], 64, 0);
    St[P][10] := -1;
    PollRc[P] := 1;
    If DllReady And ((P = 0) Or (P < NPads) Or (P = CurPad)) Then
      PollRc[P] := GpCall(FnPoll, P, LongInt(@St[P]), 0);
  End;
  If DllReady Then NPads := GpCall(FnCount, 0, 0, 0) Else NPads := 0;
  If (NPads < 0) Or (NPads > 4) Then NPads := 0;
End;

Procedure ReadInfo(P : LongInt);
Begin
  FillChar(Info, SizeOf(Info), 0);
  InfoRc := 87;
  If DllReady Then InfoRc := GpCall(FnInfo, P, LongInt(@Info), 0);
End;

Procedure ReadRaw(P : LongInt);
Begin
  RawLen := 0;
  If DllReady And (FnRaw <> 0) Then RawLen := GpCall(FnRaw, P, LongInt(@Raw), SizeOf(Raw));
  If (RawLen < 0) Or (RawLen > SizeOf(Raw)) Then RawLen := 0;
End;

Procedure ReadDesc(P : LongInt);
Begin
  DescLen := 0;
  If DllReady And (FnDesc <> 0) Then DescLen := GpCall(FnDesc, P, LongInt(@Desc), SizeOf(Desc));
  If (DescLen < 0) Or (DescLen > SizeOf(Desc)) Then DescLen := 0;
End;

Function Rumble(P, L, R : LongInt) : LongInt;
Begin
  Rumble := -1;
  If DllReady And (FnRumble <> 0) Then Rumble := GpCall(FnRumble, P, L, R);
End;

{ ==================================================================== }
{ Textes des informations                                               }
{ ==================================================================== }

Function InfoS(O : LongInt) : String;
Begin
  InfoS := ZStr(LongInt(@Info) + O, 63);
End;

Function HostTypeName(T : LongInt) : String;
Begin
  Case T Of
    1 : HostTypeName := 'UHCI';
    2 : HostTypeName := 'OHCI';
    3 : HostTypeName := 'EHCI';
    4 : HostTypeName := 'xHCI';
  Else
    HostTypeName := 'type ' + IStr(T);
  End;
End;

Function SpeedName(V : LongInt) : String;
Begin
  Case V Of
    0 : SpeedName := 'basse vitesse (1,5 Mb/s)';
    1 : SpeedName := 'pleine vitesse (12 Mb/s)';
    2 : SpeedName := 'haute vitesse (480 Mb/s)';
    3 : SpeedName := 'super vitesse (5 Gb/s)';
  Else
    SpeedName := 'vitesse ' + IStr(V);
  End;
End;

Function SpeedShort(V : LongInt) : String;
Begin
  Case V Of
    0 : SpeedShort := 'basse';
    1 : SpeedShort := 'pleine';
    2 : SpeedShort := 'haute';
    3 : SpeedShort := 'super';
  Else
    SpeedShort := '?';
  End;
End;

Function ProtoName : String;
Var S : String;
Begin
  S := InfoS(320);
  If S = '' Then
    Case Info[2] Of
      1 : S := 'Xbox 360 (XInput)';
      2 : S := 'Xbox One/Series (GIP)';
      3 : S := 'HID manette/joystick';
    Else
      S := 'inconnu';
    End;
  ProtoName := S;
End;

Function ClassName(C : LongInt) : String;
Begin
  Case C Of
    0 : ClassName := 'par interface';
    3 : ClassName := 'HID';
    9 : ClassName := 'concentrateur';
    $58 : ClassName := 'Xbox (XID)';
    $FF : ClassName := 'propre au fabricant';
  Else
    ClassName := 'classe ' + Hex2(C) + 'h';
  End;
End;

Function PadTitle : String;
Var S : String;
Begin
  S := InfoS(192);
  If S = '' Then S := InfoS(128);
  If S = '' Then S := 'Manette USB';
  PadTitle := S;
End;

{ une ligne de texte ; coupee a 74 colonnes (largeur de la vue), la
  suite en retrait sur les lignes suivantes }
Procedure AddL(S : String);
Var K, Ind, Cut : LongInt; Pre : String;
Begin
  Ind := 0;
  While (Ind < Length(S)) And (S[Ind + 1] = ' ') Do Inc(Ind);
  If Ind > 20 Then Ind := 20;
  Pre := '';
  For K := 1 To Ind + 4 Do Pre := Pre + ' ';
  While (Length(S) > 74) And (NLines < MaxLines) Do
  Begin
    Cut := 74;
    While (Cut > Ind + 12) And (S[Cut] <> ' ') Do Dec(Cut);
    If Cut <= Ind + 12 Then Cut := 74;
    Lines[NLines] := Copy(S, 1, Cut);
    Inc(NLines);
    S := Pre + Copy(S, Cut + 1, 255);
  End;
  If NLines < MaxLines Then
  Begin
    Lines[NLines] := S;
    Inc(NLines);
  End;
End;

{ titre de section (marque #1 : dessine en bleu et souligne) }
Procedure AddT(S : String);
Begin
  If NLines > 0 Then AddL('');
  AddL(#1 + S);
End;

Procedure AddKV(K, V : String);
Begin
  AddL('  ' + RPad(K, 22) + ': ' + V);
End;

Function HatStr(H : LongInt) : String;
Begin
  If (H >= 0) And (H <= 7) Then HatStr := IStr(H) + ' (' + HatName[H] + ')'
  Else HatStr := IStr(H) + ' (rien)';
End;

{ etat lu, sur une ligne }
Function StateLine(P : LongInt) : String;
Begin
  StateLine := 'B=' + Hex8(St[P][1]) + ' LX=' + IStr(St[P][2]) + ' LY=' + IStr(St[P][3]) +
               ' RX=' + IStr(St[P][4]) + ' RY=' + IStr(St[P][5]) + ' LT=' + IStr(St[P][6]) +
               ' RT=' + IStr(St[P][7]) + ' Hat=' + IStr(St[P][10]) + ' N=' + IStr(St[P][8]);
End;

Procedure AddPadList;
Var P : LongInt; S : String; Sv : Array[0..127] Of LongInt;
Begin
  AddT('Manettes connues du pilote : ' + IStr(NPads));
  Move(Info, Sv, SizeOf(Info));
  For P := 0 To 3 Do
  Begin
    ReadInfo(P);
    S := '  Manette ' + IStr(P + 1) + ' : ';
    If Connected(P) Then S := S + 'branch'#130'e'
    Else If P < NPads Then S := S + 'd'#130'branch'#130'e'
    Else S := S + 'aucune';
    If (P < NPads) And (InfoRc = 0) And ((Info[0] <> 0) Or (Info[1] <> 0)) Then
      S := S + ' - ' + Hex4(Info[0]) + ':' + Hex4(Info[1]) + ' ' + PadTitle + ' (' + ProtoName + ')';
    AddL(S);
  End;
  Move(Sv, Info, SizeOf(Info));
End;

Procedure AddPadInfo(P : LongInt);
Var S : String; B : LongInt;
Begin
  ReadInfo(P);
  AddT('Manette ' + IStr(P + 1) + ' : ' + PadTitle);
  If InfoRc <> 0 Then
  Begin
    AddL('  GpInfo a rendu ' + IStr(InfoRc) + ' : aucune information.');
    Exit;
  End;
  If Connected(P) Then S := 'branch'#130'e et pr'#136'te'
  Else If PollRc[P] = 1 Then S := 'd'#130'branch'#130'e'
  Else S := 'absente (GpPoll = ' + IStr(PollRc[P]) + ')';
  AddKV('Etat', S);
  If (Info[0] = 0) And (Info[1] = 0) Then Exit;
  AddKV('VID / PID', Hex4(Info[0]) + 'h / ' + Hex4(Info[1]) + 'h');
  S := InfoS(128); If S = '' Then S := '(aucun)';
  AddKV('Fabricant', S);
  S := InfoS(192); If S = '' Then S := '(aucun)';
  AddKV('Produit', S);
  S := InfoS(256); If S = '' Then S := '(aucun)';
  AddKV('Num'#130'ro de s'#130'rie', S);
  AddKV('Protocole', ProtoName + ' [' + IStr(Info[2]) + ']');
  AddKV('USB', Bcd(Info[7]) + ', ' + SpeedName(Info[6]));
  AddKV('Version de l''appareil', Bcd(Info[8]) + ' (bcdDevice)');
  S := HostTypeName(Info[3]) + ' n'#248 + IStr(Info[4]);
  If InfoS(384) <> '' Then S := S + ' - ' + InfoS(384);
  AddKV('Contr'#147'leur h'#147'te', S);
  AddKV('Port racine', IStr(Info[5]) + ', adresse USB ' + IStr(Info[10]));
  B := Info[18];
  AddKV('Interface', 'classe ' + Hex2(B And 255) + 'h (' + ClassName(B And 255) + '), sous-classe ' +
        Hex2((B Shr 8) And 255) + 'h, protocole ' + Hex2((B Shr 16) And 255) + 'h');
  S := 'entr'#130'e ' + Hex2(Info[11]) + 'h, sortie ';
  If Info[12] = 0 Then S := S + 'aucune' Else S := S + Hex2(Info[12]) + 'h';
  AddKV('Points d''acc'#138's', S);
  AddKV('Intervalle', IStr(Info[13]) + ' ms');
  AddKV('Paquet du point 0', IStr(Info[9]) + ' octets');
  AddKV('Taille d''un rapport', IStr(Info[17]) + ' octets');
  AddKV('Boutons / axes', IStr(Info[14]) + ' / ' + IStr(Info[15]));
  AddKV('Vibrations', OuiNon(Info[16] <> 0));
  AddKV('Erreurs de transfert', IStr(Info[19]));
  AddKV('Rapports re'#135'us', IStr(St[P][8]));
End;

Procedure AddHosts;
Var H, N, K, NP, T, E : LongInt; S : String;
Begin
  If FnHostCount = 0 Then N := 0 Else N := GpCall(FnHostCount, 0, 0, 0);
  If Not DllReady Then N := 0;
  AddT('Contr'#147'leurs USB : ' + IStr(N));
  If Not DllReady Then AddL('  (pilote absent : liste indisponible)')
  Else If N <= 0 Then AddL('  (aucun contr'#147'leur USB trouv'#130' sur le bus PCI)');
  For H := 0 To N - 1 Do
  Begin
    FillChar(HostBuf, SizeOf(HostBuf), 0);
    If GpCall(FnHostInfo, H, LongInt(@HostBuf), 0) <> 0 Then Continue;
    T := HostBuf[0];
    S := '  ' + IStr(H) + ' : ' + HostTypeName(T);
    If ZStr(LongInt(@HostBuf) + 64, 63) <> '' Then S := S + ' - ' + ZStr(LongInt(@HostBuf) + 64, 63);
    S := S + ', PCI ' + Hex4(HostBuf[1]) + ':' + Hex4(HostBuf[2]);
    AddL(S);
    S := '      bus ' + IStr((HostBuf[3] Shr 8) And 255) + ', p'#130'riph. ' + IStr((HostBuf[3] Shr 3) And 31) +
         ', fonction ' + IStr(HostBuf[3] And 7);
    If T = 1 Then S := S + ', E/S ' + Hex4(HostBuf[4]) + 'h' Else S := S + ', m'#130'moire ' + Hex8(HostBuf[4]) + 'h';
    S := S + ', IRQ ' + IStr(HostBuf[6]) + ', ' + IStr(HostBuf[5]) + ' port(s), ';
    Case HostBuf[7] Of
      0 : S := S + 'pr'#136't';
      1 : S := S + 'en erreur';
      2 : S := S + 'laiss'#130' au BIOS';
    Else
      S := S + 'Etat ' + IStr(HostBuf[7]);
    End;
    AddL(S);
    NP := HostBuf[5];
    If NP > 15 Then NP := 15;
    If FnPortInfo = 0 Then NP := 0;
    K := 1;
    While K <= NP Do
    Begin
      FillChar(PortBuf, SizeOf(PortBuf), 0);
      If GpCall(FnPortInfo, H, K, LongInt(@PortBuf)) <> 0 Then
        S := '      Port ' + LPad(IStr(K), 2) + ' : (GpPortInfo en erreur)'
      Else If PortBuf[0] = 0 Then
      Begin
        { ports vides consecutifs sur une seule ligne }
        E := K;
        While (E < NP) And (GpCall(FnPortInfo, H, E + 1, LongInt(@PortBuf)) = 0) And (PortBuf[0] = 0) Do Inc(E);
        If E > K Then S := '      Ports ' + IStr(K) + ' ' + #133 + ' ' + IStr(E) + ' : (vides)'
        Else S := '      Port ' + LPad(IStr(K), 2) + ' : (vide)';
        K := E;
      End
      Else
      Begin
        S := '      Port ' + LPad(IStr(K), 2) + ' : ' + Hex4(PortBuf[4]) + ':' + Hex4(PortBuf[5]) + ' ' +
             SpeedShort(PortBuf[2]) + ' adr. ' + IStr(PortBuf[3]) + ' cl. ' + Hex2(PortBuf[6]) + 'h';
        If PortBuf[1] = 0 Then S := S + ' (d'#130'sactiv'#130')';
        If ZStr(LongInt(@PortBuf) + 64, 63) <> '' Then S := S + ' - ' + ZStr(LongInt(@PortBuf) + 64, 63);
        If PortBuf[7] >= 0 Then S := S + ' [manette ' + IStr(PortBuf[7] + 1) + ']';
      End;
      AddL(S);
      Inc(K);
    End;
  End;
End;

{ lignes d'en-tete quand la DLL ou les manettes manquent }
Procedure AddDllState;
Begin
  If DllState = 0 Then
  Begin
    AddT('GAMEPAD.DLL est introuvable');
    AddL('  Le pilote des manettes USB n''est pas install'#130' (C:\GAMEPAD.DLL).');
  End
  Else If DllState = 1 Then
  Begin
    AddT('GAMEPAD.DLL est incompl'#138'te');
    AddL('  La fonction ' + DllMissing + ' manque : la DLL n''est pas la bonne version.');
  End
  Else If OpenRc < 0 Then
  Begin
    AddT('GpOpen a '#130'chou'#130);
    AddL('  Le pilote a rendu l''erreur ' + IStr(OpenRc) + ' (contr'#147'leurs USB introuvables ?).');
  End;
End;

{ octets en hexadecimal, 16 par ligne ; Org : decalage affiche du 1er }
Procedure AddHexDump(P : PBytes; N, Org : LongInt);
Var K, J : LongInt; S, A : String;
Begin
  K := 0;
  While K < N Do
  Begin
    S := '  ' + Hex4(Org + K) + ': ';
    A := '';
    For J := 0 To 15 Do
      If K + J < N Then
      Begin
        S := S + Hex2(P^[K + J]) + ' ';
        If (P^[K + J] >= 32) And (P^[K + J] < 127) Then A := A + Chr(P^[K + J]) Else A := A + '.';
      End
      Else S := S + '   ';
    AddL(S + ' ' + A);
    K := K + 16;
  End;
End;

Function W16(P : PBytes; O : LongInt) : LongInt;
Begin
  W16 := P^[O] Or (P^[O + 1] Shl 8);
End;

{ descripteurs : un en-tete, un decodage et les octets de chacun }
Procedure AddDescs;
Var O, L, T, A : LongInt; P : PBytes; S : String;
Begin
  AddT('Descripteurs (GpDesc) : ' + IStr(DescLen) + ' octets');
  If DescLen = 0 Then
  Begin
    AddL('  (aucun)');
    Exit;
  End;
  P := @Desc;
  O := 0;
  While O + 2 <= DescLen Do
  Begin
    L := P^[O]; T := P^[O + 1];
    If (L < 2) Or (O + L > DescLen) Then
    Begin
      AddL('  ' + Hex4(O) + ': longueur invalide (' + IStr(L) + '), reste non d'#130'cod'#130' :');
      AddHexDump(@P^[O], DescLen - O, O);
      Exit;
    End;
    S := '';
    Case T Of
      1 :
        If L >= 18 Then
        Begin
          AddL('  Appareil (01h, ' + IStr(L) + ' octets) : USB ' + Bcd(W16(P, O + 2)) + ', classe ' + Hex2(P^[O + 4]) + 'h/' +
               Hex2(P^[O + 5]) + 'h/' + Hex2(P^[O + 6]) + 'h, paquet 0 : ' + IStr(P^[O + 7]));
          S := '    VID ' + Hex4(W16(P, O + 8)) + 'h PID ' + Hex4(W16(P, O + 10)) + 'h, version ' + Bcd(W16(P, O + 12)) +
               ', cha'#140'nes ' + IStr(P^[O + 14]) + '/' + IStr(P^[O + 15]) + '/' + IStr(P^[O + 16]) +
               ', configurations : ' + IStr(P^[O + 17]);
        End
        Else S := '  Appareil (01h) trop court';
      2 :
        If L >= 9 Then
          S := '  Configuration (02h) : longueur totale ' + IStr(W16(P, O + 2)) + ', interfaces ' + IStr(P^[O + 4]) +
               ', valeur ' + IStr(P^[O + 5]) + ', attributs ' + Hex2(P^[O + 7]) + 'h, ' + IStr(P^[O + 8] * 2) + ' mA'
        Else S := '  Configuration (02h) trop courte';
      4 :
        If L >= 9 Then
          S := '  Interface (04h) : n'#248 + IStr(P^[O + 2]) + ', alternative ' + IStr(P^[O + 3]) + ', points d''acc'#138's ' +
               IStr(P^[O + 4]) + ', classe ' + Hex2(P^[O + 5]) + 'h/' + Hex2(P^[O + 6]) + 'h/' + Hex2(P^[O + 7]) + 'h (' +
               ClassName(P^[O + 5]) + ')'
        Else S := '  Interface (04h) trop courte';
      5 :
        If L >= 7 Then
        Begin
          A := P^[O + 2];
          S := '  Point d''acc'#138's (05h) : ' + Hex2(A) + 'h ';
          If (A And $80) <> 0 Then S := S + 'entr'#130'e' Else S := S + 'sortie';
          Case P^[O + 3] And 3 Of
            0 : S := S + ', contr'#147'le';
            1 : S := S + ', isochrone';
            2 : S := S + ', bloc';
            3 : S := S + ', interruption';
          End;
          S := S + ', paquet ' + IStr(W16(P, O + 4) And $7FF) + ', intervalle ' + IStr(P^[O + 6]);
        End
        Else S := '  Point d''acc'#138's (05h) trop court';
      $21 :
        If L >= 9 Then
          S := '  HID (21h) : version ' + Bcd(W16(P, O + 2)) + ', pays ' + IStr(P^[O + 4]) + ', ' + IStr(P^[O + 5]) +
               ' descripteur(s), type ' + Hex2(P^[O + 6]) + 'h de ' + IStr(W16(P, O + 7)) + ' octets'
        Else S := '  Descripteur 21h (' + IStr(L) + ' octets) : propre au fabricant (Xbox 360)';
    Else
      S := '  Descripteur de type ' + Hex2(T) + 'h (' + IStr(L) + ' octets)';
    End;
    If S <> '' Then AddL(S);
    AddHexDump(@P^[O], L, O);
    O := O + L;
  End;
End;

Procedure AddRaw(P : LongInt);
Begin
  ReadRaw(P);
  AddT('Dernier rapport (GpRaw) : ' + IStr(RawLen) + ' octets, rapport n'#248 + IStr(St[P][8]));
  If RawLen = 0 Then AddL('  (aucun rapport re'#135'u)')
  Else AddHexDump(@Raw, RawLen, 0);
  ReadDesc(P);
  AddDescs;
End;

{ lignes de la vue en cours (Informations ou Donnees brutes) }
Procedure BuildLines;
Begin
  NLines := 0;
  If Not DllReady Then AddDllState;
  If View = 1 Then
  Begin
    If DllReady Then AddPadInfo(CurPad);
    AddPadList;
    AddHosts;
  End
  Else If View = 2 Then
  Begin
    If DllReady Then
    Begin
      AddT('Etat de la manette ' + IStr(CurPad + 1) + ' (GpPoll = ' + IStr(PollRc[CurPad]) + ')');
      AddL('  ' + StateLine(CurPad));
      AddRaw(CurPad);
    End;
  End;
  If TopLine > NLines - TxtRows Then TopLine := NLines - TxtRows;
  If TopLine < 0 Then TopLine := 0;
End;

{ ==================================================================== }
{ Image en memoire                                                      }
{ ==================================================================== }

Procedure InitBmi;
Var I, A : LongInt;
Begin
  FillChar(Bmi, SizeOf(Bmi), 0);
  WrL(LongInt(@Bmi), 16);
  WrL(LongInt(@Bmi) + 4, BW);
  WrL(LongInt(@Bmi) + 8, BH);
  Bmi[12] := 1; Bmi[13] := 0;
  Bmi[14] := 8; Bmi[15] := 0;
  For I := 0 To 15 Do
  Begin
    A := 16 + I * 4;
    Bmi[A] := VgaRgb[I] And 255;
    Bmi[A + 1] := (VgaRgb[I] Shr 8) And 255;
    Bmi[A + 2] := (VgaRgb[I] Shr 16) And 255;
  End;
End;

{ police 8 x 16 du VGA (VIOCALLS) }
Procedure LoadFont;
Var P, K : LongInt; Inf : Array[0..15] Of Byte;
Begin
  FontH := 0;
  For K := 0 To 15 Do Inf[K] := 0;
  Inf[0] := 14; Inf[2] := 1;
  If VioGetFont(LongInt(@Inf), 0) <> 0 Then Exit;
  P := RdL(LongInt(@Inf) + 8);
  K := Inf[6] Or (Inf[7] Shl 8);
  If (P = 0) Or (K < 8) Or (K > 16) Then Exit;
  FontH := K;
  For K := 0 To 256 * FontH - 1 Do Font[K] := PBytes(P)^[K];
End;

Procedure Pix(X, Y, C : LongInt);
Begin
  If (X >= 0) And (X < BW) And (Y >= 0) And (Y < BH) Then Fb[(BH - 1 - Y) * BW + X] := C;
End;

{ rectangle plein (bornes comprises) }
Procedure Box(X1, Y1, X2, Y2, C : LongInt);
Var Y, B : LongInt;
Begin
  If X1 < 0 Then X1 := 0;
  If Y1 < 0 Then Y1 := 0;
  If X2 > BW - 1 Then X2 := BW - 1;
  If Y2 > BH - 1 Then Y2 := BH - 1;
  If X2 < X1 Then Exit;
  For Y := Y1 To Y2 Do
  Begin
    B := (BH - 1 - Y) * BW;
    FillChar(Fb[B + X1], X2 - X1 + 1, C);
  End;
End;

Procedure HLine(X1, X2, Y, C : LongInt);
Begin
  Box(X1, Y, X2, Y, C);
End;

Procedure VLine(X, Y1, Y2, C : LongInt);
Begin
  Box(X, Y1, X, Y2, C);
End;

Procedure Frame(X1, Y1, X2, Y2, C : LongInt);
Begin
  HLine(X1, X2, Y1, C); HLine(X1, X2, Y2, C);
  VLine(X1, Y1, Y2, C); VLine(X2, Y1, Y2, C);
End;

{ relief : clair en haut a gauche, sombre en bas a droite }
Procedure Edge(X1, Y1, X2, Y2, CL, CD : LongInt);
Begin
  HLine(X1, X2, Y1, CL); VLine(X1, Y1, Y2, CL);
  HLine(X1, X2, Y2, CD); VLine(X2, Y1, Y2, CD);
End;

Procedure Raised(X1, Y1, X2, Y2 : LongInt);
Begin
  Edge(X1, Y1, X2, Y2, cWhite, cBlack);
  Edge(X1 + 1, Y1 + 1, X2 - 1, Y2 - 1, cGray, cDGray);
End;

Procedure Sunken(X1, Y1, X2, Y2 : LongInt);
Begin
  Edge(X1, Y1, X2, Y2, cDGray, cWhite);
End;

Function ISqrt(V : LongInt) : LongInt;
Var R, Lo, Hi : LongInt;
Begin
  If V <= 0 Then
  Begin
    ISqrt := 0;
    Exit;
  End;
  { recherche par dichotomie (V < 2^30) }
  Lo := 0; Hi := 32768;
  While Hi - Lo > 1 Do
  Begin
    R := (Lo + Hi) Div 2;
    If R * R <= V Then Lo := R Else Hi := R;
  End;
  ISqrt := Lo;
End;

Procedure Disc(CX, CY, R, C : LongInt);
Var Dy, W : LongInt;
Begin
  For Dy := -R To R Do
  Begin
    W := ISqrt(R * R - Dy * Dy + R);
    HLine(CX - W, CX + W, CY + Dy, C);
  End;
End;

Procedure Ellipse(CX, CY, RX, RY, C : LongInt);
Var Dy, W : LongInt;
Begin
  For Dy := -RY To RY Do
  Begin
    W := ISqrt((RY * RY - Dy * Dy) * RX * RX Div (RY * RY));
    HLine(CX - W, CX + W, CY + Dy, C);
  End;
End;

{ cercle (contour d'un point d'epaisseur) }
Procedure Ring(CX, CY, R, C : LongInt);
Var X, Y, D : LongInt;
Begin
  X := R; Y := 0; D := 1 - R;
  While X >= Y Do
  Begin
    Pix(CX + X, CY + Y, C); Pix(CX - X, CY + Y, C); Pix(CX + X, CY - Y, C); Pix(CX - X, CY - Y, C);
    Pix(CX + Y, CY + X, C); Pix(CX - Y, CY + X, C); Pix(CX + Y, CY - X, C); Pix(CX - Y, CY - X, C);
    Inc(Y);
    If D < 0 Then D := D + 2 * Y + 1
    Else
    Begin
      Dec(X);
      D := D + 2 * (Y - X) + 1;
    End;
  End;
End;

{ rectangle aux coins arrondis (rayon R) }
Procedure RBox(X1, Y1, X2, Y2, R, C : LongInt);
Begin
  Box(X1 + R, Y1, X2 - R, Y2, C);
  Box(X1, Y1 + R, X2, Y2 - R, C);
  Disc(X1 + R, Y1 + R, R, C); Disc(X2 - R, Y1 + R, R, C);
  Disc(X1 + R, Y2 - R, R, C); Disc(X2 - R, Y2 - R, R, C);
End;

{ texte (police 8 x 16 du VGA) }
Procedure Txt(X, Y : LongInt; S : String; C : LongInt);
Var I, R, K, B, Y0 : LongInt;
Begin
  If FontH = 0 Then Exit;
  Y0 := Y + (16 - FontH) Div 2;
  For I := 1 To Length(S) Do
  Begin
    If X + (I - 1) * 8 >= BW Then Exit;
    If S[I] <> ' ' Then
      For R := 0 To FontH - 1 Do
      Begin
        B := Font[Ord(S[I]) * FontH + R];
        If B <> 0 Then
          For K := 0 To 7 Do
            If (B And ($80 Shr K)) <> 0 Then Pix(X + (I - 1) * 8 + K, Y0 + R, C);
      End;
  End;
End;

Procedure TxtC(CX, Y : LongInt; S : String; C : LongInt);
Begin
  Txt(CX - Length(S) * 4, Y, S, C);
End;

{ cadre de groupe grave, titre en haut a gauche }
Procedure Group(X1, Y1, X2, Y2 : LongInt; T : String);
Begin
  Frame(X1, Y1 + 8, X2 - 1, Y2 - 1, cDGray);
  Frame(X1 + 1, Y1 + 9, X2, Y2, cWhite);
  If T <> '' Then
  Begin
    Box(X1 + 6, Y1, X1 + 10 + Length(T) * 8, Y1 + 15, cGray);
    Txt(X1 + 8, Y1, T, cDBlue);
  End;
End;

{ bouton dessine (enfonce : On) }
Procedure Button(X1, Y1, X2, Y2 : LongInt; S : String; On : Boolean);
Begin
  Box(X1, Y1, X2, Y2, cGray);
  If On Then
  Begin
    Edge(X1, Y1, X2, Y2, cBlack, cWhite);
    Edge(X1 + 1, Y1 + 1, X2 - 1, Y2 - 1, cDGray, cGray);
    TxtC((X1 + X2) Div 2 + 1, (Y1 + Y2) Div 2 - 7, S, cBlack);
  End
  Else
  Begin
    Raised(X1, Y1, X2, Y2);
    TxtC((X1 + X2) Div 2, (Y1 + Y2) Div 2 - 8, S, cBlack);
  End;
End;

{ ==================================================================== }
{ Vue Test : la manette dessinee                                         }
{ ==================================================================== }

Function Pressed(Bit : LongInt) : Boolean;
Begin
  Pressed := Connected(CurPad) And ((St[CurPad][1] And (1 Shl Bit)) <> 0);
End;

Function Lit(Bit, COn, COff : LongInt) : LongInt;
Begin
  If Pressed(Bit) Then Lit := COn Else Lit := COff;
End;

{ bouton rond de la face (lettre au centre) }
Procedure FaceBtn(CX, CY, Bit, COn, COff : LongInt; L : String);
Var C : LongInt;
Begin
  Disc(CX, CY, 10, cBlack);
  C := Lit(Bit, COn, COff);
  Disc(CX, CY, 9, C);
  If Pressed(Bit) Then TxtC(CX + 1, CY - 8, L, cBlack) Else TxtC(CX + 1, CY - 8, L, cWhite);
End;

{ stick dans la manette : socle, chapeau decale par les axes }
Procedure PadStick(CX, CY, RB, RC, AX, AY, Bit : LongInt);
Var Dx, Dy, M : LongInt;
Begin
  Disc(CX, CY, RB, cBlack);
  Ring(CX, CY, RB - 2, cDGray);
  M := RB - RC - 1;
  If Connected(CurPad) Then
  Begin
    Dx := AX * M Div 32768;
    Dy := -AY * M Div 32768;
  End
  Else
  Begin
    Dx := 0; Dy := 0;
  End;
  Disc(CX + Dx, CY + Dy, RC + 1, cBlack);
  Disc(CX + Dx, CY + Dy, RC, Lit(Bit, cCyan, cDGray));
  Ring(CX + Dx, CY + Dy, RC - 4, Lit(Bit, cWhite, cGray));
End;

{ gachette en barre verticale (0..255) }
Procedure TrigBar(X, Y1, Y2, V : LongInt; L : String);
Var H : LongInt;
Begin
  TxtC(X + 9, Y1 - 18, L, cBlack);
  Box(X, Y1, X + 18, Y2, cWhite);
  Sunken(X - 1, Y1 - 1, X + 19, Y2 + 1);
  H := V * (Y2 - Y1 - 1) Div 255;
  If V > 0 Then Box(X + 1, Y2 - 1 - H, X + 17, Y2 - 1, cBlue);
  TxtC(X + 9, Y2 + 4, IStr(V), cBlack);
End;

Procedure DrawPad;
Var P, LT, RT, Hat, K, C : LongInt; On : Boolean;
Begin
  P := CurPad;
  On := Connected(P);
  If On Then
  Begin
    LT := St[P][6]; RT := St[P][7]; Hat := St[P][10];
  End
  Else
  Begin
    LT := 0; RT := 0; Hat := -1;
  End;
  If LT < 0 Then LT := 0;
  If LT > 255 Then LT := 255;
  If RT < 0 Then RT := 0;
  If RT > 255 Then RT := 255;
  { gachettes (derriere) }
  Box(213, 61, 263, 82, cBlack);
  Box(214, 62, 262, 81, cGray);
  If LT > 0 Then Box(214, 81 - LT * 19 Div 255, 262, 81, cCyan);
  Box(369, 61, 419, 82, cBlack);
  Box(370, 62, 418, 81, cGray);
  If RT > 0 Then Box(370, 81 - RT * 19 Div 255, 418, 81, cCyan);
  TxtC(238, 62, 'LT', cBlack);
  TxtC(394, 62, 'RT', cBlack);
  { boutons d'epaule }
  RBox(203, 79, 277, 99, 6, cBlack);
  RBox(204, 80, 276, 98, 5, Lit(4, cCyan, cGray));
  RBox(355, 79, 429, 99, 6, cBlack);
  RBox(356, 80, 428, 98, 5, Lit(5, cCyan, cGray));
  { corps : contour noir puis gris fonce }
  Ellipse(316, 142, 120, 52, cBlack);
  Disc(240, 190, 42, cBlack);
  Disc(392, 190, 42, cBlack);
  Ellipse(316, 142, 118, 50, cDGray);
  Disc(240, 190, 40, cDGray);
  Disc(392, 190, 40, cDGray);
  { boutons du centre : View, Xbox, Menu, Partager }
  Disc(296, 122, 7, cBlack); Disc(296, 122, 6, Lit(6, cCyan, cGray));
  Disc(336, 122, 7, cBlack); Disc(336, 122, 6, Lit(7, cCyan, cGray));
  Disc(316, 104, 11, cBlack); Disc(316, 104, 10, Lit(10, cWhite, cGray));
  Ring(316, 104, 6, cBlack);
  Disc(316, 142, 5, cBlack); Disc(316, 142, 4, Lit(15, cCyan, cGray));
  { sticks }
  PadStick(252, 132, 21, 13, St[P][2], St[P][3], 8);
  PadStick(346, 172, 19, 12, St[P][4], St[P][5], 9);
  { croix : la croix est allumee par les boutons 11..14 ou par le hat }
  Box(280, 152, 292, 188, cBlack);
  Box(268, 164, 304, 176, cBlack);
  C := cGray;
  If Pressed(11) Or (Hat = 7) Or (Hat = 0) Or (Hat = 1) Then C := cCyan;
  Box(281, 153, 291, 163, C);
  C := cGray;
  If Pressed(12) Or (Hat = 3) Or (Hat = 4) Or (Hat = 5) Then C := cCyan;
  Box(281, 177, 291, 187, C);
  C := cGray;
  If Pressed(13) Or (Hat = 5) Or (Hat = 6) Or (Hat = 7) Then C := cCyan;
  Box(269, 165, 279, 175, C);
  C := cGray;
  If Pressed(14) Or (Hat = 1) Or (Hat = 2) Or (Hat = 3) Then C := cCyan;
  Box(293, 165, 303, 175, C);
  Box(281, 165, 291, 175, cDGray);
  { A B X Y }
  FaceBtn(382, 149, 0, cGreen, cDGreen, 'A');
  FaceBtn(400, 131, 1, cRed, cDRed, 'B');
  FaceBtn(364, 131, 2, cBlue, cDBlue, 'X');
  FaceBtn(382, 113, 3, cYellow, cBrown, 'Y');
  { gachettes en barres et croix en angle (a gauche et a droite) }
  TrigBar(140, 76, 196, LT, 'LT');
  TrigBar(474, 76, 196, RT, 'RT');
  TxtC(66, 58, 'Croix (hat)', cBlack);
  Disc(66, 128, 37, cWhite);
  Ring(66, 128, 37, cDGray);
  Disc(66, 128, 5, cGray);
  For K := 0 To 7 Do
  Begin
    If K = Hat Then C := cCyan Else C := cGray;
    Disc(66 + HatDX[K], 128 + HatDY[K], 6, cBlack);
    Disc(66 + HatDX[K], 128 + HatDY[K], 5, C);
  End;
  If (Hat >= 0) And (Hat <= 7) Then TxtC(66, 172, HatName[Hat], cBlack)
  Else TxtC(66, 172, '(rien)', cDGray);
  TxtC(66, 190, 'Hat = ' + IStr(Hat), cBlack);
End;

{ diagramme d'un stick : cercle, croix, point et valeurs }
Procedure StickPanel(X1 : LongInt; T : String; AX, AY, Bit : LongInt);
Var CX, CY, Dx, Dy, C : LongInt;
Begin
  Group(X1, 250, X1 + 150, 396, T);
  CX := X1 + 75; CY := 306;
  If Pressed(Bit) Then C := cCyan Else C := cWhite;
  Disc(CX, CY, 38, C);
  Ring(CX, CY, 38, cBlack);
  Ring(CX, CY, 4, cGray);
  HLine(CX - 37, CX + 37, CY, cGray);
  VLine(CX, CY - 37, CY + 37, cGray);
  If Connected(CurPad) Then
  Begin
    Dx := AX * 34 Div 32768;
    Dy := -AY * 34 Div 32768;
    Disc(CX + Dx, CY + Dy, 4, cRed);
    Ring(CX + Dx, CY + Dy, 5, cBlack);
  End;
  Txt(X1 + 20, 350, 'X = ' + LPad(IStr(AX), 6), cBlack);
  Txt(X1 + 20, 368, 'Y = ' + LPad(IStr(AY), 6), cBlack);
End;

Procedure ButtonGrid;
Var K, X, Y, C, T : LongInt; S : String; On : Boolean;
Begin
  Group(162, 250, 470, 396, 'Boutons (masque de 32 bits)');
  For K := 0 To 31 Do
  Begin
    X := 168 + (K Mod 8) * 37;
    Y := 270 + (K Div 8) * 18;
    If K < 16 Then S := BtnName[K] Else S := IStr(K);
    On := Pressed(K);
    If On Then
    Begin
      Case K Of
        0 : C := cGreen;
        1 : C := cRed;
        2 : C := cBlue;
        3 : C := cYellow;
      Else
        C := cCyan;
      End;
      T := cBlack;
      If K = 2 Then T := cWhite;
    End
    Else
    Begin
      C := cWhite;
      T := cDGray;
    End;
    Box(X, Y, X + 34, Y + 15, C);
    Frame(X, Y, X + 34, Y + 15, cDGray);
    TxtC(X + 18, Y, S, T);
  End;
  If Connected(CurPad) Then
  Begin
    Txt(170, 346, 'Masque : ' + Hex8(St[CurPad][1]) + 'h', cBlack);
    ReadInfo(CurPad);
    If InfoRc = 0 Then
      Txt(170, 364, 'Boutons : ' + IStr(Info[14]) + ', axes : ' + IStr(Info[15]) + ', vibreur : ' + OuiNon(Info[16] <> 0), cBlack);
  End;
End;

{ message a la place des valeurs : pas de DLL ou pas de manette }
Procedure NoPadPanel;
Var Y : LongInt;
Begin
  Box(8, 252, 623, 394, cWhite);
  Sunken(7, 251, 624, 395);
  Y := 258;
  If DllState = 0 Then
  Begin
    TxtC(316, Y, 'GAMEPAD.DLL est introuvable', cRed);
    Txt(20, Y + 24, 'Le pilote des manettes USB n''est pas install'#130' : copiez GAMEPAD.DLL dans', cBlack);
    Txt(20, Y + 40, 'C:\ (composant Multim'#130'dia de l''installation) et relancez Manette de jeu.', cBlack);
  End
  Else If DllState = 1 Then
  Begin
    TxtC(316, Y, 'GAMEPAD.DLL est incompl'#138'te', cRed);
    Txt(20, Y + 24, 'La fonction ' + DllMissing + ' manque : installez la version de GAMEPAD.DLL', cBlack);
    Txt(20, Y + 40, 'livr'#130'e avec ce syst'#138'me.', cBlack);
  End
  Else If OpenRc < 0 Then
  Begin
    TxtC(316, Y, 'Le pilote n''a pas d'#130'marr'#130' (GpOpen = ' + IStr(OpenRc) + ')', cRed);
    Txt(20, Y + 24, 'Aucun contr'#147'leur USB utilisable n''a '#130't'#130' trouv'#130' sur le bus PCI.', cBlack);
    Txt(20, Y + 40, 'Voir Affichage -> Informations pour la liste des contr'#147'leurs.', cBlack);
  End
  Else
  Begin
    TxtC(316, Y, 'Aucune manette branch'#130'e', cRed);
    Txt(20, Y + 24, 'Branchez une manette USB (Xbox 360, Xbox One/Series ou HID) ; elle est', cBlack);
    Txt(20, Y + 40, 'reconnue d''elle-m'#136'me en quelques instants.', cBlack);
  End;
  Txt(20, Y + 64, 'VirtualBox : menu P'#130'riph'#130'riques -> USB -> choisir la manette.', cDBlue);
  Txt(20, Y + 80, 'QEMU (essai) : SET GAMEPAD=TEST dans AUTOEXEC.BAT et -device usb-tablet :', cDBlue);
  Txt(20, Y + 96, 'la tablette est pr'#130'sent'#130'e comme une manette (X/Y -> stick gauche).', cDBlue);
  If TestEnv Then Txt(20, Y + 116, 'Le mode d''essai (GAMEPAD=TEST) est actif.', cDGreen)
  Else Txt(20, Y + 116, 'F5 ou Manette -> Rechercher les manettes : relire la liste.', cDGray);
End;

Procedure DrawTest;
Var P, Age : LongInt; S : String;
Begin
  P := CurPad;
  { en-tete }
  If Connected(P) Then
  Begin
    ReadInfo(P);
    S := 'Manette ' + IStr(P + 1) + ' : ' + PadTitle + ' - ' + ProtoName + ' - ' + Hex4(Info[0]) + ':' + Hex4(Info[1]);
    If Length(S) > 76 Then S := Copy(S, 1, 76);
    Txt(8, 32, S, cDBlue);
  End
  Else
  Begin
    S := 'Manette ' + IStr(P + 1) + ' : ';
    If Not DllReady Then S := S + 'pilote absent' Else S := S + 'aucune manette branch'#130'e';
    Txt(8, 32, S, cDRed);
  End;
  DrawPad;
  { statistiques a droite }
  Txt(510, 58, 'Paquets', cDBlue);
  Txt(510, 74, IStr(St[P][8]), cBlack);
  Txt(510, 96, 'Paquets/s', cDBlue);
  If Connected(P) Then Txt(510, 112, IStr(Rate), cBlack) Else Txt(510, 112, '-', cBlack);
  Txt(510, 134, 'Dernier', cDBlue);
  If Connected(P) And (St[P][8] > 0) Then
  Begin
    { au dixieme de seconde : la valeur ne change pas a chaque lecture }
    Age := MsNow - St[P][9];
    If Age < 0 Then Age := 0;
    Age := Age Div 100 * 100;
    S := 'il y a ' + IStr(Age) + ' ms';
    Txt(510, 150, S, cBlack);
  End
  Else Txt(510, 150, '-', cBlack);
  Button(508, 196, 624, 222, 'Vibrations...', False);
  If Connected(P) Then
  Begin
    StickPanel(6, 'Stick gauche', St[P][2], St[P][3], 8);
    ButtonGrid;
    StickPanel(476, 'Stick droit', St[P][4], St[P][5], 9);
  End
  Else NoPadPanel;
End;

{ vues de texte : Informations et Donnees brutes }
Procedure DrawText;
Var K, L, Y, TH, TY : LongInt; S : String;
Begin
  Box(5, 30, 608, 394, cWhite);
  Sunken(4, 29, 609, 395);
  For K := 0 To TxtRows - 1 Do
  Begin
    L := TopLine + K;
    If L >= NLines Then Break;
    Y := TxtY0 + K * 16;
    S := Lines[L];
    If (Length(S) > 0) And (S[1] = #1) Then
    Begin
      S := Copy(S, 2, 90);
      If Length(S) > 74 Then S := Copy(S, 1, 74);
      Txt(10, Y, S, cDBlue);
      HLine(10, 10 + Length(S) * 8, Y + 15, cDBlue);
    End
    Else
    Begin
      If Length(S) > 74 Then S := Copy(S, 1, 74);
      Txt(10, Y, S, cBlack);
    End;
  End;
  { barre de defilement }
  Box(611, 29, 627, 395, cGray);
  Button(611, 29, 627, 45, #24, False);
  Button(611, 379, 627, 395, #25, False);
  Box(612, 46, 626, 378, cDGray);
  If NLines > TxtRows Then
  Begin
    TH := 332 * TxtRows Div NLines;
    If TH < 12 Then TH := 12;
    TY := 46 + (332 - TH) * TopLine Div (NLines - TxtRows);
    Box(612, TY, 626, TY + TH, cGray);
    Raised(612, TY, 626, TY + TH);
  End
  Else
  Begin
    Box(612, 46, 626, 378, cGray);
    Raised(612, 46, 626, 378);
  End;
End;

Procedure RenderAll;
Var K, X, W, C : LongInt; S : String;
Begin
  Box(0, 0, BW - 1, BH - 1, cGray);
  { onglets des vues }
  X := 4;
  For K := 0 To 2 Do
  Begin
    W := Length(ViewName[K]) * 8 + 20;
    If K = View Then
    Begin
      Box(X, 2, X + W, TopH, cGray);
      HLine(X, X + W, 2, cWhite);
      VLine(X, 2, TopH, cWhite);
      VLine(X + W, 2, TopH, cBlack);
      VLine(X + W - 1, 3, TopH, cDGray);
      Txt(X + 10, 6, ViewName[K], cBlack);
    End
    Else
    Begin
      Box(X, 5, X + W, TopH - 1, cGray);
      HLine(X, X + W, 5, cWhite);
      VLine(X, 5, TopH - 1, cWhite);
      VLine(X + W, 5, TopH - 1, cDGray);
      Txt(X + 10, 8, ViewName[K], cDGray);
    End;
    X := X + W + 2;
  End;
  { choix de la manette : boutons 1..4 avec voyant }
  Txt(456, 6, 'Manette :', cBlack);
  For K := 0 To 3 Do
  Begin
    X := 536 + K * 23;
    Button(X, 2, X + 21, 23, IStr(K + 1), K = CurPad);
    { voyant : vert branchee, rouge connue mais debranchee }
    If Connected(K) Or (K < NPads) Then
    Begin
      If Connected(K) Then C := cGreen Else C := cRed;
      Box(X + 14, 5, X + 18, 9, cBlack);
      Box(X + 15, 6, X + 17, 8, C);
    End;
  End;
  HLine(0, BW - 1, TopH, cWhite);
  { corps }
  If View = 0 Then DrawTest Else DrawText;
  { barre d'etat }
  Box(2, StatY, BW - 3, BH - 2, cGray);
  Sunken(2, StatY, BW - 3, BH - 2);
  If DllState = 0 Then S := 'GAMEPAD.DLL absente'
  Else If DllState = 1 Then S := 'GAMEPAD.DLL incompl'#138'te'
  Else If OpenRc < 0 Then S := 'Pilote : erreur ' + IStr(OpenRc)
  Else
  Begin
    S := IStr(NPads) + ' manette(s)';
    If Connected(CurPad) Then S := S + ' - manette ' + IStr(CurPad + 1) + ' branch'#130'e, ' + IStr(St[CurPad][8]) + ' paquets'
    Else S := S + ' - manette ' + IStr(CurPad + 1) + ' : rien';
  End;
  Txt(8, StatY + 2, S, cBlack);
  If View > 0 Then
  Begin
    If NLines > 0 Then S := 'Ligne ' + IStr(TopLine + 1) + '/' + IStr(NLines) Else S := '';
    Txt(BW - 8 - 8 * 26, StatY + 2, S, cBlack);
  End;
  If AutoOn Then Txt(BW - 8 - 8 * 12, StatY + 2, 'Auto. 30 ms', cDBlue)
  Else Txt(BW - 8 - 8 * 12, StatY + 2, 'Arr'#136't'#130'e', cDRed);
End;

{ recopie d'un rectangle de l'image (coordonnees depuis le haut) }
Procedure BlitRect(H, X1, Y1, X2, Y2 : LongInt);
Var P : Array[0..7] Of LongInt;
Begin
  If X1 < 0 Then X1 := 0;
  If Y1 < 0 Then Y1 := 0;
  If X2 > BW - 1 Then X2 := BW - 1;
  If Y2 > BH - 1 Then Y2 := BH - 1;
  If (X2 < X1) Or (Y2 < Y1) Then Exit;
  P[0] := X1; P[1] := CH - 1 - Y2; P[2] := X2 + 1; P[3] := CH - Y1;
  P[4] := X1; P[5] := BH - 1 - Y2; P[6] := X2 + 1; P[7] := BH - Y1;
  Dummy := GpiDrawBits(H, LongInt(@Fb), LongInt(@Bmi), 4, LongInt(@P), $CC, 0);
End;

{ recopie ce qui a change depuis l'image precedente : l'image est vue
  par bandes de 16 lignes ; dans chaque bande, de la premiere a la
  derniere colonne changee ; les bandes voisines sont reunies }
Procedure Present;
Var A, B : PLongs; R, K, Base, Band, BX1, BX2, X1, X2, Y1, Y2, Hps, L4 : LongInt; Any : Boolean;
Begin
  If Not PrevOk Then
  Begin
    Hps := WinGetPS(MainCl);
    If Hps = 0 Then Exit;
    BlitRect(Hps, 0, 0, BW - 1, BH - 1);
    Dummy := WinReleasePS(Hps);
    Move(Fb, Prev, SizeOf(Fb));
    PrevOk := True;
    Exit;
  End;
  A := @Fb; B := @Prev;
  L4 := BW Div 4;
  Hps := 0;
  Any := False;
  X1 := 0; X2 := -1; Y1 := 0; Y2 := -1;
  For Band := 0 To (BH + 15) Div 16 - 1 Do
  Begin
    BX1 := BW; BX2 := -1;
    For R := Band * 16 To Band * 16 + 15 Do
      If R < BH Then
      Begin
        Base := (BH - 1 - R) * L4;
        For K := 0 To L4 - 1 Do
          If A^[Base + K] <> B^[Base + K] Then
          Begin
            If K * 4 < BX1 Then BX1 := K * 4;
            If K * 4 + 3 > BX2 Then BX2 := K * 4 + 3;
          End;
      End;
    If BX2 >= 0 Then
    Begin
      If Any Then
      Begin
        { bande voisine : reunie au rectangle en cours }
        If BX1 < X1 Then X1 := BX1;
        If BX2 > X2 Then X2 := BX2;
        Y2 := Band * 16 + 15;
      End
      Else
      Begin
        X1 := BX1; X2 := BX2; Y1 := Band * 16; Y2 := Band * 16 + 15;
        Any := True;
      End;
    End
    Else If Any Then
    Begin
      If Hps = 0 Then Hps := WinGetPS(MainCl);
      If Hps <> 0 Then BlitRect(Hps, X1, Y1, X2, Y2);
      Any := False;
    End;
  End;
  If Any Then
  Begin
    If Hps = 0 Then Hps := WinGetPS(MainCl);
    If Hps <> 0 Then BlitRect(Hps, X1, Y1, X2, Y2);
  End;
  If Hps <> 0 Then Dummy := WinReleasePS(Hps);
  Move(Fb, Prev, SizeOf(Fb));
End;

Procedure Paint(H : LongInt);
Var Hps : LongInt; Rc : Array[0..3] Of LongInt;
Begin
  Rc[0] := 0; Rc[1] := 0; Rc[2] := CW; Rc[3] := CH;
  Hps := WinBeginPaint(H, 0, LongInt(@Rc));
  If Hps = 0 Then Exit;
  If Dirty Then
  Begin
    If View > 0 Then BuildLines;
    RenderAll;
    Dirty := False;
  End;
  BlitRect(Hps, 0, 0, BW - 1, BH - 1);
  Move(Fb, Prev, SizeOf(Fb));
  PrevOk := True;
  Dummy := WinEndPaint(Hps);
End;

{ redessine dans l'image puis recopie ce qui a change }
Procedure Update;
Begin
  If MainCl = 0 Then Exit;
  If View > 0 Then BuildLines;
  RenderAll;
  Dirty := False;
  Present;
End;

{ ==================================================================== }
{ Commandes                                                             }
{ ==================================================================== }

Procedure MenuCheck(Id : LongInt; On : Boolean);
Begin
  If MenuH = 0 Then Exit;
  If On Then Dummy := WinSendMsg(MenuH, MM_SETITEMATTR, Id Or $10000, MIA_CHECKED Or (MIA_CHECKED Shl 16))
  Else Dummy := WinSendMsg(MenuH, MM_SETITEMATTR, Id Or $10000, MIA_CHECKED);
End;

Procedure SyncMenu;
Var K : LongInt;
Begin
  For K := 0 To 3 Do MenuCheck(cmPad0 + K, K = CurPad);
  For K := 0 To 2 Do MenuCheck(cmView0 + K, K = View);
  MenuCheck(cmAuto, AutoOn);
  If PmwOem = 1 Then MenuCheck(cmBios, MnxBiosGet);
End;

Procedure StartPoll;
Begin
  If AutoOn And (InDlg = 0) And Not TimerOn And (MainCl <> 0) Then
  Begin
    Dummy := WinStartTimer(Hab, MainCl, TM_POLL, PollMs);
    TimerOn := True;
  End;
End;

Procedure StopPoll;
Begin
  If TimerOn Then
  Begin
    Dummy := WinStopTimer(Hab, MainCl, TM_POLL);
    TimerOn := False;
  End;
End;

{ boite de message (minuterie arretee pendant qu'elle est ouverte) }
Function Box2(Cap : String; Fl : LongInt) : LongInt;
Begin
  Inc(InDlg);
  StopPoll;
  Box2 := WinMessageBox(HWND_DESKTOP, MainFr, LongInt(@BigBuf), Z(Cap), 0, Fl Or MB_MOVEABLE);
  Dec(InDlg);
  StartPoll;
End;

Procedure MsgBox(S1, S2, S3 : String; Ico : LongInt);
Begin
  BigLen := 0;
  BigAdd(S1); BigAdd(S2); BigAdd(S3);
  Dummy := Box2('Manette de jeu', MB_OK Or Ico);
End;

{ une lecture : etats, debit par seconde }
{ La lecture (GpPoll) se fait a chaque minuterie ; le dessin est espace
  de sorte qu'il prenne au plus la moitie du temps : PM n'est pas
  preempte, un programme qui dessine sans arret ralentirait le bureau. }
Procedure Tick;
Var T, P, K, Mask, T0 : LongInt; Chg : Boolean;
Begin
  PollAll;
  P := CurPad;
  T := MsNow;
  If T - RateT0 >= 1000 Then
  Begin
    Rate := (St[P][8] - RateN0) * 1000 Div (T - RateT0);
    If Rate < 0 Then Rate := 0;
    RateT0 := T; RateN0 := St[P][8];
    Dirty := True;
  End;
  Chg := False;
  For K := 0 To 10 Do
    If St[P][K] <> LastSt[K] Then
      If K <> 9 Then Chg := True;
  Mask := NPads Shl 8;
  For K := 0 To 3 Do
    If Connected(K) Then Mask := Mask Or (1 Shl K);
  If Mask <> LastMask Then Chg := True;
  LastMask := Mask;
  If (View = 1) And (T - LastInfoT >= 1000) Then
  Begin
    LastInfoT := T;
    Chg := True;
  End;
  Move(St[P], LastSt, 64);
  If Chg Then DrawPending := True;
  If (DrawPending Or Dirty) And (T - NextDraw >= 0) Then
  Begin
    T0 := MsNow;
    Update;
    DrawPending := False;
    T := MsNow;
    NextDraw := T + (T - T0);
  End;
End;

{ F5 : la DLL est recherchee de nouveau si elle manquait, GpOpen est
  rappele s'il avait echoue ; sinon GpPoll suffit (le pilote enumere
  lui-meme les manettes branchees ou debranchees) }
Procedure Rescan;
Begin
  If DllState = 0 Then
  Begin
    LoadDll;
    GpStart;
  End
  Else If (DllState = 2) And (OpenRc < 0) Then GpStart;
  RateT0 := MsNow; RateN0 := 0; Rate := 0;
  PollAll;
  FillChar(LastSt, SizeOf(LastSt), $FF);
  Dirty := True;
  Update;
End;

{ Pasdows 95 : GAMEPAD.DLL prend ou laisse les controleurs USB tenus par
  le BIOS ; le pilote est rouvert pour appliquer le choix }
Procedure ToggleBios;
Begin
  MnxBiosSet(Not MnxBiosGet);
  GpStop;
  GpStart;
  SyncMenu;
  Rescan;
End;

Procedure SetPad(P : LongInt);
Begin
  If (P < 0) Or (P > 3) Then Exit;
  CurPad := P;
  TopLine := 0;
  RateT0 := MsNow; RateN0 := St[P][8]; Rate := 0;
  SyncMenu;
  Dirty := True;
  Update;
End;

Procedure SetView(V : LongInt);
Begin
  If (V < 0) Or (V > 2) Then Exit;
  If V <> View Then TopLine := 0;
  View := V;
  SyncMenu;
  Dirty := True;
  Update;
End;

Procedure SetAuto(On : Boolean);
Begin
  AutoOn := On;
  If On Then StartPoll Else StopPoll;
  SyncMenu;
  Update;
End;

Procedure Scroll(N : LongInt);
Begin
  If View = 0 Then Exit;
  TopLine := TopLine + N;
  If TopLine > NLines - TxtRows Then TopLine := NLines - TxtRows;
  If TopLine < 0 Then TopLine := 0;
  Update;
End;

{ rapport complet dans un fichier texte ; rend le code d'erreur }
Function SaveReport(Name : String) : LongInt;
Var F : Text; K, P, E, SvTop : LongInt; S : String;
Begin
  Assign(F, Name);
  Rewrite(F);
  E := IOResult;
  If E <> 0 Then
  Begin
    SaveReport := E;
    Exit;
  End;
  WriteLn(F, 'Manette de jeu - rapport - OS2-Zero');
  WriteLn(F, '===================================');
  PollAll;
  NLines := 0;
  AddDllState;
  If DllReady Then
  Begin
    AddPadList;
    For P := 0 To 3 Do
      If (P < NPads) Or Connected(P) Then
      Begin
        AddPadInfo(P);
        AddL('  Etat lu : ' + StateLine(P));
        AddRaw(P);
      End;
  End;
  AddHosts;
  For K := 0 To NLines - 1 Do
  Begin
    S := Lines[K];
    If (Length(S) > 0) And (S[1] = #1) Then
    Begin
      S := Copy(S, 2, 90);
      WriteLn(F, S);
      E := Length(S);
      S := '';
      While Length(S) < E Do S := S + '-';
      WriteLn(F, S);
    End
    Else WriteLn(F, S);
  End;
  Close(F);
  SaveReport := IOResult;
  SvTop := TopLine;
  Dirty := True;
  TopLine := SvTop;
End;

Procedure DoSave;
Var E : LongInt;
Begin
  BigLen := 0;
  BigAdd('Enregistrer le rapport dans ' + MnxRptPath + ' ?'#10#10);
  BigAdd('Il contient les manettes, leurs '#130'tats, les donn'#130'es'#10);
  BigAdd('brutes, les descripteurs, les contr'#147'leurs USB'#10);
  BigAdd('et leurs ports.');
  If Box2('Enregistrer le rapport', MB_OKCANCEL Or MB_QUERY) <> MBID_OK Then Exit;
  E := SaveReport(MnxRptPath);
  If E = 0 Then MsgBox('Rapport enregistr'#130' dans ' + MnxRptPath + '.', '', '', MB_ICONINFO)
  Else MsgBox('SYS' + IStr(E) + ': Impossible d'''#130'crire ' + MnxRptPath + '.', '', '', MB_ICONEXCLAMATION);
  Update;
End;

{ boites de message : lignes de 56 caracteres au plus (la boite coupe
  les lignes plus longues) }
Procedure ShowHelp;
Begin
  BigLen := 0;
  BigAdd('Manette de jeu essaie la manette USB en service.'#10#10);
  BigAdd('Onglets (menu Affichage, touche Tab) :'#10);
  BigAdd('- Test : boutons, sticks, g'#131'chettes, croix ;'#10);
  BigAdd('- Informations : VID/PID, protocole, USB, ports ;'#10);
  BigAdd('- Donn'#130'es brutes : rapport et descripteurs.'#10#10);
  BigAdd('Touches 1 '#133' 4 ou boutons du haut : choix de la'#10);
  BigAdd('manette (voyant vert : branch'#130'e, rouge : d'#130'branch'#130'e).'#10);
  BigAdd('V : vibrations ; F5 : rechercher les manettes.'#10);
  BigAdd('Fichier -> Enregistrer le rapport : ' + MnxRptPath + '.'#10#10);
  BigAdd('Sans manette : VirtualBox, P'#130'riph'#130'riques -> USB ;'#10);
  BigAdd('essai sous QEMU : SET GAMEPAD=TEST (AUTOEXEC.BAT)'#10);
  BigAdd('et -device usb-tablet.');
  Dummy := Box2('Utilisation', MB_OK Or MB_ICONINFO);
End;

Procedure ShowButtons;
Var K : LongInt;
Begin
  BigLen := 0;
  BigAdd('Masque des boutons (GpPoll, convention XInput) :'#10#10);
  For K := 0 To 15 Do
  Begin
    BigAdd(LPad(IStr(K), 2) + ' ' + BtnLong[K]);
    If (K And 1) = 0 Then BigAdd(RPad('', 25 - Length(BtnLong[K]))) Else BigAdd(#10);
  End;
  BigAdd('16 '#133' 31 : autres boutons des manettes HID'#10#10);
  BigAdd('Sticks : -32768 '#133' 32767 (droite et haut > 0).'#10);
  BigAdd('G'#131'chettes LT et RT : 0 '#133' 255.'#10);
  BigAdd('Croix en angle (hat) : -1 rien, 0 haut,'#10);
  BigAdd('1 haut-droite, 2 droite ... 7 haut-gauche.');
  Dummy := Box2('Boutons et axes', MB_OK Or MB_ICONINFO);
End;

Procedure About;
Begin
  MsgBox('Manette de jeu - OS2-Zero'#10#10'Essai et informations sur les manettes USB (Xbox 360,',
         ' Xbox One/Series, HID) par le pilote GAMEPAD.DLL.'#10#10,
         'Sylvain Maltais - www.gladir.com/os2-0', MB_ICONINFO);
End;

{ ==================================================================== }
{ Boite des vibrations                                                  }
{ ==================================================================== }

Procedure DBar(Hps, X1, Y1, X2, Y2, C : LongInt);
Var P : Array[0..1] Of LongInt;
Begin
  If (X2 < X1) Or (Y2 < Y1) Then Exit;
  Dummy := GpiSetColor(Hps, C);
  P[0] := X1; P[1] := VDH - 1 - Y2;
  Dummy := GpiMove(Hps, LongInt(@P[0]));
  P[0] := X2; P[1] := VDH - 1 - Y1;
  Dummy := GpiBox(Hps, 3, LongInt(@P[0]), 0, 0);
End;

Procedure DTxt(Hps, X, Y : LongInt; S : String; C : LongInt);
Var P : Array[0..1] Of LongInt;
Begin
  If S = '' Then Exit;
  Dummy := GpiSetColor(Hps, C);
  P[0] := X; P[1] := VDH - Y - 13;
  Dummy := GpiCharStringAt(Hps, LongInt(@P[0]), Length(S), Z2(S));
End;

Function SlY(K : LongInt) : LongInt;
Begin
  SlY := 58 + K * 52;
End;

Procedure DrawSlider(Hps, K, V : LongInt; T : String);
Var Y, X : LongInt;
Begin
  Y := SlY(K);
  DBar(Hps, 8, Y - 24, VDW - 9, Y + 22, rGris);
  If VibSel = K Then DTxt(Hps, 12, Y - 22, '>', rBleu);
  DTxt(Hps, 24, Y - 22, T, rNoir);
  { piste }
  DBar(Hps, 24, Y, 300, Y + 15, rOmbre);
  DBar(Hps, 25, Y + 1, 300, Y + 15, rBlanc);
  DBar(Hps, 26, Y + 2, 299, Y + 14, rBlanc);
  X := 26 + V * 262 Div 255;
  If X > 26 Then DBar(Hps, 26, Y + 2, X, Y + 14, rCyan);
  { curseur }
  DBar(Hps, X - 4, Y - 3, X + 5, Y + 18, rNoir);
  DBar(Hps, X - 4, Y - 3, X + 4, Y + 17, rBlanc);
  DBar(Hps, X - 3, Y - 2, X + 4, Y + 17, rOmbre);
  DBar(Hps, X - 3, Y - 2, X + 3, Y + 16, rGris);
  DTxt(Hps, 312, Y, LPad(IStr(V), 3) + ' ', rNoir);
End;

Procedure VibStatus(Hps : LongInt);
Var S : String;
Begin
  DBar(Hps, 8, 158, VDW - 9, 174, rGris);
  If Not Connected(CurPad) Then S := 'Aucune manette branch'#130'e.'
  Else If VibRc = -2 Then S := 'Moteurs '#133' l''arr'#136't.'
  Else If VibRc = 0 Then S := 'GpRumble(' + IStr(VibL) + ', ' + IStr(VibR) + ') : bon.'
  Else If VibRc = 50 Then S := 'Cette manette n''a pas de vibreur (50).'
  Else S := 'GpRumble a rendu ' + IStr(VibRc) + '.';
  If PatStep >= 0 Then S := 'Motif d''essai : ' + IStr(PatStep + 1) + '/' + IStr(PatN);
  DTxt(Hps, 12, 158, S, rRouge);
End;

Procedure VibPaintAll(Hps : LongInt);
Var S : String;
Begin
  Dummy := GpiCreateLogColorTable(Hps, 0, 3, 0, 0, 0);
  DBar(Hps, 0, 0, VDW - 1, VDH - 1, rGris);
  S := 'Manette ' + IStr(CurPad + 1) + ' : ';
  If Connected(CurPad) Then
  Begin
    ReadInfo(CurPad);
    S := S + PadTitle;
    If (InfoRc = 0) And (Info[16] = 0) Then S := S + ' (sans vibreur)';
  End
  Else S := S + 'aucune';
  If Length(S) > 44 Then S := Copy(S, 1, 44);
  DTxt(Hps, 12, 8, S, rBleu);
  DrawSlider(Hps, 0, VibL, 'Moteur gauche (gros) :');
  DrawSlider(Hps, 1, VibR, 'Moteur droit (petit) :');
  VibStatus(Hps);
End;

Procedure VibRedraw;
Var Hps : LongInt;
Begin
  Hps := WinGetPS(VibCl);
  If Hps = 0 Then Exit;
  Dummy := GpiCreateLogColorTable(Hps, 0, 3, 0, 0, 0);
  DrawSlider(Hps, 0, VibL, 'Moteur gauche (gros) :');
  DrawSlider(Hps, 1, VibR, 'Moteur droit (petit) :');
  VibStatus(Hps);
  Dummy := WinReleasePS(Hps);
End;

Procedure VibApply;
Begin
  If VibL < 0 Then VibL := 0;
  If VibL > 255 Then VibL := 255;
  If VibR < 0 Then VibR := 0;
  If VibR > 255 Then VibR := 255;
  VibRc := Rumble(CurPad, VibL, VibR);
  If (VibL = 0) And (VibR = 0) And (VibRc = 0) Then VibRc := -2;
  VibRedraw;
End;

{ curseur sous la souris : 0, 1 ou -1 }
Function VibHit(Y : LongInt) : LongInt;
Var K : LongInt;
Begin
  VibHit := -1;
  For K := 0 To 1 Do
    If (Y >= SlY(K) - 4) And (Y <= SlY(K) + 19) Then VibHit := K;
End;

Procedure VibSetFromX(K, X : LongInt);
Var V : LongInt;
Begin
  V := (X - 26) * 255 Div 262;
  If V < 0 Then V := 0;
  If V > 255 Then V := 255;
  PatStep := -1;
  If K = 0 Then VibL := V Else VibR := V;
  VibApply;
End;

Procedure PatStart;
Begin
  PatStep := 0;
  PatLeft := PatT[0];
  VibL := PatL[0]; VibR := PatR[0];
  VibApply;
End;

Procedure PatTick;
Begin
  { le pilote est scrute : GpPoll sert les transferts en cours }
  PollAll;
  If PatStep < 0 Then Exit;
  PatLeft := PatLeft - 50;
  If PatLeft > 0 Then Exit;
  Inc(PatStep);
  If (PatStep >= PatN) Or (PatT[PatStep] = 0) Then
  Begin
    PatStep := -1;
    VibL := 0; VibR := 0;
    VibApply;
    Exit;
  End;
  PatLeft := PatT[PatStep];
  VibL := PatL[PatStep]; VibR := PatR[PatStep];
  VibApply;
End;

Function VibProc(H, Msg, Mp1, Mp2 : LongInt) : LongInt;
Var Ps, Fl, Vk, Y, K, Cc : LongInt; Rc : Array[0..3] Of LongInt;
Begin
  VibProc := 0;
  Case Msg Of
    WM_PAINT :
      Begin
        Rc[0] := 0; Rc[1] := 0; Rc[2] := VDW; Rc[3] := VDH;
        Ps := WinBeginPaint(H, 0, LongInt(@Rc));
        If Ps <> 0 Then
        Begin
          VibPaintAll(Ps);
          Dummy := WinEndPaint(Ps);
        End;
      End;
    WM_ERASEBACKGROUND : VibProc := 0;
    WM_TIMER : If (Mp1 And $FFFF) = TM_VIB Then PatTick;
    WM_BUTTON1DOWN :
      Begin
        Y := VDH - 1 - ((Mp1 Shr 16) And $FFFF);
        K := VibHit(Y);
        If K >= 0 Then
        Begin
          VibSel := K;
          VibDrag := K;
          VibSetFromX(K, Mp1 And $FFFF);
        End;
        Dummy := WinSetFocus(HWND_DESKTOP, H);
        VibProc := 1;
      End;
    WM_MOUSEMOVE :
      Begin
        If VibDrag >= 0 Then VibSetFromX(VibDrag, Mp1 And $FFFF);
        VibProc := WinDefWindowProc(H, Msg, Mp1, Mp2);
      End;
    WM_BUTTON1UP :
      Begin
        VibDrag := -1;
        VibProc := 1;
      End;
    WM_COMMAND :
      Case Mp1 And $FFFF Of
        ID_VTEST : PatStart;
        ID_VSTOP :
          Begin
            PatStep := -1;
            VibL := 0; VibR := 0;
            VibApply;
          End;
        ID_VCLOSE : VibEnd := 1;
      End;
    WM_CHAR :
      Begin
        Fl := Mp1 And $FFFF; Vk := (Mp2 Shr 16) And $FFFF; Cc := Mp2 And $FFFF;
        VibProc := 1;
        If (Fl And KC_KEYUP) <> 0 Then VibProc := WinDefWindowProc(H, Msg, Mp1, Mp2)
        Else If ((Fl And KC_VIRTUALKEY) <> 0) And (Vk = VK_ESC) Then VibEnd := 1
        Else If ((Fl And KC_VIRTUALKEY) <> 0) And ((Vk = VK_ENTER) Or (Vk = VK_NEWLINE)) Then PatStart
        Else If ((Fl And KC_VIRTUALKEY) <> 0) And ((Vk = VK_UP) Or (Vk = VK_DOWN)) Then
        Begin
          VibSel := 1 - VibSel;
          VibRedraw;
        End
        Else If ((Fl And KC_VIRTUALKEY) <> 0) And ((Vk = VK_LEFT) Or (Vk = VK_RIGHT)) Then
        Begin
          If Vk = VK_LEFT Then K := -16 Else K := 16;
          PatStep := -1;
          If VibSel = 0 Then VibL := VibL + K Else VibR := VibR + K;
          VibApply;
        End
        Else If ((Fl And KC_CHAR) <> 0) And ((Cc = Ord('g')) Or (Cc = Ord('G'))) Then
        Begin
          VibSel := 0;
          VibRedraw;
        End
        Else If ((Fl And KC_CHAR) <> 0) And ((Cc = Ord('d')) Or (Cc = Ord('D'))) Then
        Begin
          VibSel := 1;
          VibRedraw;
        End
        Else If ((Fl And KC_CHAR) <> 0) And ((Cc = Ord('t')) Or (Cc = Ord('T'))) Then PatStart
        Else If ((Fl And KC_CHAR) <> 0) And ((Cc = Ord('a')) Or (Cc = Ord('A'))) Then
          Dummy := WinPostMsg(H, WM_COMMAND, ID_VSTOP, 0)
        Else VibProc := WinDefWindowProc(H, Msg, Mp1, Mp2);
      End;
    WM_CLOSE : VibEnd := 1;
  Else
    VibProc := WinDefWindowProc(H, Msg, Mp1, Mp2);
  End;
End;

Procedure VibButton(S : String; X, W, Id, Style : LongInt);
Var Hb : LongInt;
Begin
  Hb := WinCreateWindow(VibCl, WC_BUTTON, Z(S), WS_VISIBLE Or WS_TABSTOP Or BS_PUSHBUTTON Or Style,
                        X, 10, W, 28, VibCl, HWND_TOP, Id, 0, 0);
  If Id = ID_VTEST Then VibBtnTest := Hb;
End;

{ boite de dialogue modale des vibrations }
Procedure VibDialog;
Var Fl, X, Y, W, H : LongInt; Rc : Array[0..3] Of LongInt; Qm : Array[0..7] Of LongInt;
Begin
  If Not VibReg Then
  Begin
    Dummy := WinRegisterClass(Hab, Z('ManetteVib'), LongInt(@VibProc), 0, 0);
    VibReg := True;
  End;
  Inc(InDlg);
  StopPoll;
  VibL := 0; VibR := 0; VibRc := -2; VibSel := 0; VibDrag := -1; PatStep := -1; VibEnd := 0;
  Fl := FCF_TITLEBAR Or FCF_SYSMENU Or FCF_DLGBORDER;
  VibCl := 0;
  VibFr := WinCreateStdWindow(HWND_DESKTOP, 0, LongInt(@Fl), Z('ManetteVib'), Z2('Vibrations'), 0, 0, 0, LongInt(@VibCl));
  If VibFr = 0 Then
  Begin
    Dec(InDlg);
    StartPoll;
    Exit;
  End;
  VibButton('~Tester les vibrations', 12, 184, ID_VTEST, BS_DEFAULT);
  VibButton('~Arr'#136't', 204, 76, ID_VSTOP, 0);
  VibButton('Fermer', 288, 80, ID_VCLOSE, 0);
  Rc[0] := 0; Rc[1] := 0; Rc[2] := VDW; Rc[3] := VDH;
  Dummy := WinCalcFrameRect(VibFr, LongInt(@Rc), 0);
  W := Rc[2] - Rc[0]; H := Rc[3] - Rc[1];
  X := (WinQuerySysValue(HWND_DESKTOP, SV_CXSCREEN) - W) Div 2;
  Y := (WinQuerySysValue(HWND_DESKTOP, SV_CYSCREEN) - H) Div 2;
  If X < 0 Then X := 0;
  If Y < 0 Then Y := 0;
  Dummy := WinSetWindowPos(VibFr, HWND_TOP, X, Y, W, H, SWP_SIZE Or SWP_MOVE Or SWP_ZORDER Or SWP_SHOW Or SWP_ACTIVATE);
  Dummy := WinEnableWindow(MainFr, 0);
  Dummy := WinSetActiveWindow(HWND_DESKTOP, VibFr);
  Dummy := WinSetFocus(HWND_DESKTOP, VibCl);
  Dummy := WinStartTimer(Hab, VibCl, TM_VIB, 50);
  While VibEnd = 0 Do
    If WinGetMsg(Hab, LongInt(@Qm), 0, 0, 0) = 0 Then
    Begin
      VibEnd := 1;
      Dummy := WinPostMsg(MainCl, WM_QUIT, 0, 0);
    End
    Else Dummy := WinDispatchMsg(Hab, LongInt(@Qm));
  Dummy := WinStopTimer(Hab, VibCl, TM_VIB);
  Dummy := Rumble(CurPad, 0, 0);
  Dummy := WinEnableWindow(MainFr, 1);
  Dummy := WinSetActiveWindow(HWND_DESKTOP, MainFr);
  Dummy := WinDestroyWindow(VibFr);
  VibFr := 0; VibCl := 0;
  Dummy := WinSetFocus(HWND_DESKTOP, MainCl);
  Dec(InDlg);
  StartPoll;
  Dirty := True;
  Update;
End;

{ ==================================================================== }
{ Fenetre principale                                                    }
{ ==================================================================== }

Procedure Click(X, Y : LongInt);
Var K, XX, W : LongInt;
Begin
  If Y < TopH Then
  Begin
    XX := 4;
    For K := 0 To 2 Do
    Begin
      W := Length(ViewName[K]) * 8 + 20;
      If (X >= XX) And (X <= XX + W) Then SetView(K);
      XX := XX + W + 2;
    End;
    For K := 0 To 3 Do
      If (X >= 536 + K * 23) And (X <= 557 + K * 23) Then SetPad(K);
    Exit;
  End;
  If View = 0 Then
  Begin
    If (X >= 508) And (X <= 624) And (Y >= 196) And (Y <= 222) Then VibDialog;
  End
  Else If (X >= 611) And (X <= 627) Then
  Begin
    If Y <= 45 Then Scroll(-1)
    Else If Y >= 379 Then Scroll(1)
    Else If Y < 212 Then Scroll(-(TxtRows - 1))
    Else Scroll(TxtRows - 1);
  End;
End;

Function MainProc(H, Msg, Mp1, Mp2 : LongInt) : LongInt;
Var Id, Fl, Vk, Cc : LongInt;
Begin
  MainProc := 0;
  Case Msg Of
    WM_PAINT : Paint(H);
    WM_ERASEBACKGROUND : MainProc := 0;
    WM_TIMER : If ((Mp1 And $FFFF) = TM_POLL) And (InDlg = 0) Then Tick;
    WM_BUTTON1DOWN, WM_BUTTON1DBLCLK :
      Begin
        Dummy := WinSetFocus(HWND_DESKTOP, H);
        Click(Mp1 And $FFFF, CH - 1 - ((Mp1 Shr 16) And $FFFF));
        MainProc := 1;
      End;
    WM_COMMAND :
      Begin
        Id := Mp1 And $FFFF;
        Case Id Of
          cmSave : DoSave;
          cmQuit : Dummy := WinPostMsg(H, WM_QUIT, 0, 0);
          cmScan : Rescan;
          cmPad0..cmPad0 + 3 : SetPad(Id - cmPad0);
          cmVib : VibDialog;
          cmBios : ToggleBios;
          cmView0..cmView0 + 2 : SetView(Id - cmView0);
          cmAuto : SetAuto(Not AutoOn);
          cmHelp : ShowHelp;
          cmBtnHelp : ShowButtons;
          cmAbout : About;
        End;
      End;
    WM_CHAR :
      Begin
        Fl := Mp1 And $FFFF; Vk := (Mp2 Shr 16) And $FFFF; Cc := Mp2 And $FFFF;
        MainProc := 1;
        If (Fl And KC_KEYUP) <> 0 Then MainProc := WinDefWindowProc(H, Msg, Mp1, Mp2)
        Else If (Fl And KC_VIRTUALKEY) <> 0 Then
          Case Vk Of
            VK_F1 : ShowHelp;
            VK_F3 : Dummy := WinPostMsg(H, WM_QUIT, 0, 0);
            VK_F5 : Rescan;
            VK_TAB : SetView((View + 1) Mod 3);
            VK_BACKTAB : SetView((View + 2) Mod 3);
            VK_UP : Scroll(-1);
            VK_DOWN : Scroll(1);
            VK_PAGEUP : Scroll(-(TxtRows - 1));
            VK_PAGEDOWN : Scroll(TxtRows - 1);
            VK_HOME : Scroll(-MaxLines);
            VK_END : Scroll(MaxLines);
          Else
            MainProc := WinDefWindowProc(H, Msg, Mp1, Mp2);
          End
        Else If ((Fl And KC_CHAR) <> 0) And (Cc >= Ord('1')) And (Cc <= Ord('4')) Then SetPad(Cc - Ord('1'))
        Else If ((Fl And KC_CHAR) <> 0) And ((Cc = Ord('v')) Or (Cc = Ord('V'))) Then VibDialog
        Else MainProc := WinDefWindowProc(H, Msg, Mp1, Mp2);
      End;
    WM_CLOSE : Dummy := WinPostMsg(H, WM_QUIT, 0, 0);
  Else
    MainProc := WinDefWindowProc(H, Msg, Mp1, Mp2);
  End;
End;

{ --- menus (gabarit de PM) --- }

Procedure MAdd(Id : LongInt; S : String);
Begin
  If Id = 0 Then S16(@MnTpl, MnLen, MIS_SEPARATOR) Else S16(@MnTpl, MnLen, MIS_TEXT);
  S16(@MnTpl, MnLen + 2, 0);
  S16(@MnTpl, MnLen + 4, Id);
  MnLen := MnLen + 6;
  If Id <> 0 Then
  Begin
    PutZ(LongInt(@MnTpl) + MnLen, S);
    MnLen := MnLen + Length(S) + 1;
  End;
  Inc(MnCnt);
End;

Procedure MSubBegin(Id : LongInt; S : String);
Begin
  S16(@MnTpl, MnLen, MIS_TEXT Or MIS_SUBMENU);
  S16(@MnTpl, MnLen + 2, 0);
  S16(@MnTpl, MnLen + 4, Id);
  MnLen := MnLen + 6;
  PutZ(LongInt(@MnTpl) + MnLen, S);
  MnLen := MnLen + Length(S) + 1;
  MnSubOuter := MnCnt + 1;
  MnSubHdr := MnLen;
  MnLen := MnLen + 6;
  MnCnt := 0;
End;

Procedure MSubEnd;
Begin
  S16(@MnTpl, MnSubHdr, MnLen - MnSubHdr);
  S16(@MnTpl, MnSubHdr + 2, 0);
  S16(@MnTpl, MnSubHdr + 4, MnCnt);
  MnCnt := MnSubOuter;
End;

Procedure BuildMenu;
Begin
  MnLen := 6; MnCnt := 0;
  MSubBegin(300, '~Fichier');
  MAdd(cmSave, '~Enregistrer le rapport...');
  MAdd(0, '');
  MAdd(cmQuit, '~Quitter'#9'F3');
  MSubEnd;
  MSubBegin(301, '~Manette');
  MAdd(cmScan, '~Rechercher les manettes'#9'F5');
  MAdd(0, '');
  MAdd(cmPad0, 'Manette ~1'#9'1');
  MAdd(cmPad0 + 1, 'Manette ~2'#9'2');
  MAdd(cmPad0 + 2, 'Manette ~3'#9'3');
  MAdd(cmPad0 + 3, 'Manette ~4'#9'4');
  MAdd(0, '');
  MAdd(cmVib, '~Vibrations...'#9'V');
  If PmwOem = 1 Then
  Begin
    MAdd(0, '');
    MAdd(cmBios, 'Prendre les contr'#147'leurs tenus par le ~BIOS');
  End;
  MSubEnd;
  MSubBegin(302, '~Affichage');
  MAdd(cmView0, '~Test');
  MAdd(cmView0 + 1, '~Informations');
  MAdd(cmView0 + 2, '~Donn'#130'es brutes');
  MAdd(0, '');
  MAdd(cmAuto, 'Actualisation a~utomatique');
  MSubEnd;
  MSubBegin(303, 'A~ide');
  MAdd(cmHelp, '~Utilisation'#9'F1');
  MAdd(cmBtnHelp, '~Boutons et axes');
  MAdd(0, '');
  MAdd(cmAbout, '~A propos de Manette de jeu...');
  MSubEnd;
  S16(@MnTpl, 0, MnLen); S16(@MnTpl, 2, 0); S16(@MnTpl, 4, MnCnt);
  MenuH := WinCreateMenu(MainFr, LongInt(@MnTpl));
End;

{ ==================================================================== }
{ Mode /TEST : sortie sur COM1 et la sortie standard                    }
{ ==================================================================== }

{ /TEST : COM1 (comme les autres programmes d'OS2-Zero) ; /TEST /CON :
  sortie standard seulement (lancee depuis la console serie, la sortie
  standard va deja sur COM1 : les deux en meme temps doubleraient tout) }
Var
  ToCon : Boolean;

Procedure Out(S : String);
Begin
  If ToCon Then MnxCon(S) Else ComOut(S);
End;

Procedure RunTest;
Var K, P, N : LongInt; S : String;
Begin
  Out('MANETTE /TEST');
  Case DllState Of
    0 : Out('GAMEPAD.DLL : absente');
    1 : Out('GAMEPAD.DLL : incomplete (' + DllMissing + ' manque)');
  Else
    Out('GAMEPAD.DLL : chargee');
  End;
  If DllState = 2 Then Out('GpOpen = ' + IStr(OpenRc));
  If TestEnv Then Out('GAMEPAD=TEST');
  PollAll;
  PollAll;
  Out('GpCount = ' + IStr(NPads));
  NLines := 0;
  AddDllState;
  If DllReady Then
  Begin
    AddPadList;
    For P := 0 To 3 Do
      If (P < NPads) Or Connected(P) Then
      Begin
        AddPadInfo(P);
        ReadRaw(P);
        AddL('  GpRaw = ' + IStr(RawLen) + ' octets');
        ReadDesc(P);
        AddL('  GpDesc = ' + IStr(DescLen) + ' octets');
      End;
  End;
  AddHosts;
  For K := 0 To NLines - 1 Do
  Begin
    S := Lines[K];
    If (Length(S) > 0) And (S[1] = #1) Then S := '== ' + Copy(S, 2, 90);
    Out(S);
  End;
  If DllReady Then
    For N := 1 To 10 Do
    Begin
      Dummy := DosSleep(100);
      PollAll;
      For P := 0 To 3 Do
        If Connected(P) Then Out('Etat ' + IStr(N) + ' manette ' + IStr(P + 1) + ' : ' + StateLine(P));
    End;
  { duree du dessin d'une image complete (vue Test) }
  LoadFont;
  Out('Police : 8 x ' + IStr(FontH));
  K := MsNow;
  For N := 1 To 10 Do RenderAll;
  Out('Dessin de la vue Test : ' + IStr((MsNow - K) Div 10) + ' ms par image');
  If DllReady Then
  Begin
    For P := 0 To 3 Do
      If Connected(P) Then Out('GpRumble manette ' + IStr(P + 1) + ' (0,0) = ' + IStr(Rumble(P, 0, 0)));
  End;
  GpStop;
  Out('MANETTE /TEST : fin');
End;

Var
  Fl, CX, CY, K, E, PV : LongInt;
  Rc : Array[0..3] Of LongInt;
  S : String;
  TestMode : Boolean;

Begin
  TestMode := False; ToCon := False;
  For K := 1 To ParamCount Do
  Begin
    S := ParamStr(K);
    If (S = '/?') Or (S = '-?') Then
    Begin
      MnxCon('MANETTE : Manette de jeu - essai et informations sur les manettes USB.');
      MnxCon('');
      MnxCon('Syntaxe : MANETTE [/TEST [/CON]]');
      MnxCon('');
      MnxCon('  /TEST  '#130'crire les informations et quelques '#130'tats sur COM1 (sans fen'#136'tre)');
      MnxCon('  /CON   avec /TEST : sur la sortie standard au lieu de COM1');
      If MnxConNew Then DosSleep(8000);
      Halt(0);
    End;
    If (S = '/TEST') Or (S = '/test') Or (S = '-TEST') Then TestMode := True;
    If (S = '/CON') Or (S = '/con') Then ToCon := True;
  End;
  CurPad := 0; View := 0; TopLine := 0; NLines := 0; NPads := 0; InDlg := 0;
  AutoOn := True; TimerOn := False; Dirty := True; PrevOk := False; VibReg := False;
  MainCl := 0; MainFr := 0; MenuH := 0; VibFr := 0; VibCl := 0;
  FillChar(St, SizeOf(St), 0);
  FillChar(LastSt, SizeOf(LastSt), $FF);
  For K := 0 To 3 Do PollRc[K] := 1;
  PV := 0;
  TestEnv := False;
  If DosScanEnv(Z('GAMEPAD'), LongInt(@PV)) = 0 Then
    If PV <> 0 Then
    Begin
      S := ZStr(PV, 20);
      TestEnv := (S = 'TEST') Or (S = 'test') Or (S = 'Test');
    End;
  LoadDll;
  GpStart;
  If TestMode Then
  Begin
    RunTest;
    Halt(0);
  End;
  PollAll;
  PollAll;
  RateT0 := MsNow; RateN0 := St[0][8]; Rate := 0; LastInfoT := 0;
  LastMask := -1; NextDraw := 0; DrawPending := False;
  Hab := WinInitialize(0);
  Hmq := WinCreateMsgQueue(Hab, 0);
  LoadFont;
  InitBmi;
  Dummy := WinRegisterClass(Hab, Z('ManetteMain'), LongInt(@MainProc), 0, 0);
  Fl := FCF_TITLEBAR Or FCF_SYSMENU Or FCF_MINBUTTON Or FCF_DLGBORDER Or FCF_TASKLIST;
  MainFr := WinCreateStdWindow(HWND_DESKTOP, 0, LongInt(@Fl), Z('ManetteMain'), Z2('Manette de jeu'),
                               0, 0, 0, LongInt(@MainCl));
  If MainFr = 0 Then
  Begin
    GpStop;
    Halt(1);
  End;
  BuildMenu;
  SyncMenu;
  Rc[0] := 0; Rc[1] := 0; Rc[2] := CW; Rc[3] := CH;
  Dummy := WinCalcFrameRect(MainFr, LongInt(@Rc), 0);
  CX := WinQuerySysValue(HWND_DESKTOP, SV_CXSCREEN); CY := WinQuerySysValue(HWND_DESKTOP, SV_CYSCREEN);
  E := CX - (Rc[2] - Rc[0]);
  If E < 0 Then E := 0;
  K := CY - (Rc[3] - Rc[1]);
  If K < 0 Then K := 0;
  Dummy := WinSetWindowPos(MainFr, HWND_TOP, E Div 2, K Div 2, Rc[2] - Rc[0], Rc[3] - Rc[1],
                           SWP_SIZE Or SWP_MOVE Or SWP_ZORDER Or SWP_SHOW Or SWP_ACTIVATE);
  Dummy := WinSetFocus(HWND_DESKTOP, MainCl);
  StartPoll;
  While WinGetMsg(Hab, LongInt(@Qmsg), 0, 0, 0) <> 0 Do Dummy := WinDispatchMsg(Hab, LongInt(@Qmsg));
  StopPoll;
  Dummy := Rumble(CurPad, 0, 0);
  GpStop;
  Dummy := WinDestroyWindow(MainFr);
End.
