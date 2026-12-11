{ @author: Sylvain Maltais (support@gladir.com)
  @created: 2026, 2026 (Pasdows 95)
  @website(https://www.gladir.com/pasdows95)
  @abstract(Target: WPC -CW32)
  @description: BACKGAM - jeu de backgammon contre l'ordinateur pour le
                Presentation Manager d'OS/2-0 (dossier Jeux du bureau).
}

Program BACKGAM;

{$APPTYPE GUI}
{$R-,S-,I-}

{ Compilation : WPC -CW32 APPS\BACKGAM.PAS BACKGAM.EXE   (Pasdows 95)

  Portage pour Windows 95 du jeu du Presentation Manager BACKGAM.PAS du
  projet OS2-0 : le code du jeu est inchange ; les fonctions de PM
  qu'il appelle sont reecrites sur USER32, GDI32 et KERNEL32 (voir la
  couche PM -> Win32 plus bas).

  Portage vers OS/2-0 du prototype BACKGAM.PAS du depot 7iles (Turbo
  Pascal et BGI, coups tapes au clavier par lettres de fleches) : fenetre
  de Presentation Manager avec menus, souris, plateau en bois, des, panneau
  des joueurs, barre d'etat et apparence d'OS/2. Les regles completes y
  sont : barre, entree, pions frappes, sortie (bear off), obligation de
  jouer le plus de des possible (ou le plus fort), doubles joues quatre
  fois, gammon et backgammon.

  Vous jouez les pions blancs, de la case 24 vers votre jan interieur
  (cases 1 a 6, en bas a droite) puis vous les sortez dans le plateau de
  droite ; l'ordinateur joue les noirs en sens inverse. Le premier qui a
  sorti ses quinze pions gagne (gammon : l'autre n'en a sorti aucun,
  points doubles ; backgammon : il lui en reste en plus sur la barre ou
  dans le jan interieur du gagnant, points triples).

  Souris : Lancer les des (bouton, ou clic sur le plateau), puis cliquer
  un de ses pions (les cases ou il peut aller sont marquees d'un point
  jaune) et la case d'arrivee (ou le plateau de sortie). Clavier : Espace
  ou Entree (lancer les des), Ctrl+Z (annuler les pions joues dans le
  tour), Echap (deselectionner), F2 (nouvelle partie), F1 (regles).
  Niveaux de l'ordinateur : Facile (coups au hasard) et Normal (evaluation
  de toutes les suites de coups : course, pions exposes, cases faites,
  barrages).
  Parametres : /SEED:n (hasard reproductible, pour les essais) ; /AUTO
  (l'ordinateur joue les deux couleurs : demonstration et essais). }

Const
  WM_SIZE = $0007; WM_COMMAND = $0020; WM_PAINT = $0023; WM_TIMER = $0024; WM_CLOSE = $0029; WM_QUIT = $002A;
  WM_BUTTON1DOWN = $0071; WM_CHAR = $007A;
  FCF_TITLEBAR = 1; FCF_SYSMENU = 2; FCF_MINBUTTON = $10; FCF_DLGBORDER = $100; FCF_TASKLIST = $800;
  HWND_DESKTOP = 1; HWND_TOP = 3;
  SWP_SIZE = 1; SWP_MOVE = 2; SWP_ZORDER = 4; SWP_SHOW = 8; SWP_ACTIVATE = $80;
  MIS_TEXT = 1; MIS_SEPARATOR = 4; MIS_SUBMENU = $10; MIA_CHECKED = $2000; MIA_DISABLED = $4000;
  MM_SETITEMATTR = $0192;
  MB_OK = 0; MB_YESNO = 4; MB_INFORMATION = $30; MB_QUERY = $10; MB_MOVEABLE = $4000; MBID_YES = 6;
  KC_CHAR = 1; KC_VIRTUALKEY = 2; KC_CTRL = $10; KC_ALT = $20; KC_KEYUP = $40;
  VK_NEWLINE = $08; VK_ESC = $0F; VK_SPACE = $10; VK_ENTER = $1E;
  VK_F1 = $20; VK_F2 = $21;
  CLR_WHITE = -2; CLR_BLACK = -1; CLR_BLUE = 1; CLR_RED = 2; CLR_PINK = 3; CLR_GREEN = 4; CLR_CYAN = 5;
  CLR_YELLOW = 6; CLR_DARKGRAY = 8; CLR_DARKBLUE = 9; CLR_DARKRED = 10; CLR_DARKGREEN = 12;
  CLR_DARKCYAN = 13; CLR_BROWN = 14; CLR_PALEGRAY = 15;
  CM_NEW = 101; CM_UNDO = 102; CM_ROLL = 103; CM_QUIT = 104;
  CM_EASY = 121; CM_NORMAL = 122;
  CM_RULES = 301; CM_ABOUT = 302;
  { joueurs }
  SH = 1; SC = 2;                   { vous (blancs), l'ordinateur (noirs) }
  IBarH = 25; IBarC = 26; IOffH = 27; IOffC = 28;
  { plateau (zone client, Y vers le bas) }
  BdL = 8; BdT = 8; BdR = 459; BdB = 379;
  FL = 18; FR = 228; BarX = 198; PtW = 30;
  FT = 26; FB = 361; PtH = 136; MidY = 193;
  TrayX = 418;
  Rad = 13;
  PnX = 472; PW = 142;
  CWant = 624; CHWant = 412;
  Inf = 100000000;

Type
  TBg = Array[0..28] Of LongInt;    { 1..24 cases (> 0 blancs, < 0 noirs) ; barres ; sortis }
  TDc = Array[0..4] Of LongInt;     { des restants ([4] = nombre) }

Var
  Hab, Hmq, Frame, Client, Dummy, CW, CH, Hps : LongInt;
  Bd, TurnB : TBg;                  { position ; position au debut du tour }
  Dc, TurnDc : TDc;
  Turn, Phase, Wait, Over, Level, Seed, AutoAll, Sel, CurMax, Roll1, Roll2 : LongInt;
  WinsH, WinsC : LongInt;
  QR, QD : Array[0..3] Of LongInt;  { coups prevus de l'ordinateur }
  NQ, IQ : LongInt;
  LastTo : Array[0..3] Of LongInt;  { cases d'arrivee du dernier tour de l'ordinateur }
  NLast : LongInt;
  { recherche }
  PathR, PathD, BestR, BestD : Array[0..3] Of LongInt;
  BestV, BestN, SearchS, HiDie, HiReq, NLeaf : LongInt;
  BHit, CpuHit : Boolean;
  ShownSig : Array[0..40] Of LongInt;
  DestA : Array[0..25] Of LongInt;  { cases d'arrivee permises du pion choisi (0 : sortie) }
  Msg, LMsg : String;
  NameZ, NameZ2, TxtBuf : Array[0..1023] Of Byte;
  MenuT : Array[0..1023] Of Byte;
  MenuLen : LongInt;
  Font : Array[0..4095] Of Byte;
  FontH : LongInt;
  Qmsg : Array[0..7] Of LongInt;


{ ==================================================================== }
{ Couche PM -> Win32 : les fonctions du Presentation Manager utilisees  }
{ par le jeu, reecrites sur USER32, GDI32 et KERNEL32                   }
{ ==================================================================== }
{ Le code du jeu est celui d'OS2-0, inchange : il appelle WinXxx, GpiXxx,
  DosGetDateTime, VioGetFont et KbdGetStatus comme sous OS/2. Ici :

  - une seule fenetre : le cadre (Frame) et la zone client (Client) sont
    la meme fenetre de Windows ; sa procedure (PmwProc) traduit les
    messages de Windows en messages de PM (WM_PAINT 23h, WM_CHAR 7Ah,
    WM_BUTTON1DOWN 71h, WM_TIMER 24h, WM_COMMAND 20h...) pour la
    procedure du jeu (MainProc) ; ce que le jeu laisse a WinDefWindowProc
    revient a DefWindowProcA (Alt+F4, F10, lettres soulignees des menus) ;
  - clavier : WM_KEYDOWN des touches sans caractere (fleches, F1 a F12...)
    et WM_CHAR deviennent WM_CHAR de PM (KC_VIRTUALKEY, KC_CHAR,
    KC_SCANCODE, KC_SHIFT, KC_CTRL, KC_ALT, KC_KEYUP, codes VK_ de PM) ;
  - coordonnees : origine de PM en bas a gauche, convertie avec la
    hauteur de la zone client ; rectangles de PM (bords droit et haut
    exclus) ;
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
  { decalage vertical de la police dans la cellule de 8 x 16 }
  PmwFontDy : LongInt;
  PmwPenC, PmwPenH, PmwBrC, PmwBrH : Array[0..15] Of LongInt;
  PmwPenN, PmwBrN : LongInt;
  PmwOA : Array[0..255] Of Byte;
  PmwOAOk : Boolean;
  PmwWav : Array[0..1, 0..65536 + 44 - 1] Of Byte;
  PmwWavN : LongInt;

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
  Else If (C >= 0) And (C <= 15) Then PmwRgb := PmwClrTab[C]
  Else If C > 15 Then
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
  If PmwWnd = 0 Then Exit;
  R[3] := 0;
  If XwGetClientRect(PmwWnd, LongInt(@R)) <> 0 Then PmwCH := R[3];
End;

{ contexte pret pour PM : police OEM 8 x 16, texte opaque }
Function PmwSetup(Dc : LongInt) : LongInt;
Begin
  If Dc <> 0 Then
  Begin
    If PmwFontH <> 0 Then PmwDummy := XwSelectObject(Dc, PmwFontH);
    PmwDummy := XwSetBkMode(Dc, 2);
  End;
  PmwCurX := 0; PmwCurY := 0; PmwClr := 7;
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
  R := MainProc(H, M, Mp1, Mp2);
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
        PmwCH := (LP Shr 16) And $FFFF;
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
        Mp1 := (LP And $FFFF) Or (((PmwCH - 1 - ((LP Shr 16) And $FFFF)) And $FFFF) Shl 16);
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
{ Police des textes (WinDrawText, VioGetFont). Pasdows 95 donne la police
  8 x 16 de l'ecran sous le nom Terminal. Windows (95 a 11) n'a pas de
  Terminal 8 x 16 (tailles 8 x 8, 8 x 12, 10 x 18, 12 x 16...) : il en
  prenait une autre, plus large ou plus haute, et les caracteres sortaient
  coupes et decales. On y demande donc Terminal 8 x 12 (police OEM des
  fenetres DOS, page 437/850, toujours presente), centree dans la cellule
  de 8 x 16 ; sa taille reelle est verifiee (GetTextMetrics) et, a defaut,
  on prend Lucida Console (TrueType, jeu OEM, sans lissage). }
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
  { Tm[0] hauteur, Tm[5] et Tm[6] largeurs moyenne et maximale }
  If (Tm[0] >= 8) And (Tm[0] <= 16) And (Tm[5] = 8) And (Tm[6] <= 9) Then
  Begin
    PmwFontH := F;
    PmwFontDy := (16 - Tm[0]) Div 2;
    PmwFontTry := True;
  End
  Else PmwDummy := XwDeleteObject(F);
End;

Procedure PmwFontSel;
Begin
  PmwFontDy := 0;
  If PmwOem <> 1 Then
  Begin
    If PmwFontTry(12, 8, 0, 'Terminal') Then Exit;
    If PmwFontTry(16, 8, 3, 'Lucida Console') Then Exit;
    If PmwFontTry(14, 8, 3, 'Lucida Console') Then Exit;
    If PmwFontTry(16, 8, 3, 'Courier New') Then Exit;
  End;
  PmwFontDy := 0;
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
  C[0] := 8; { CS_DBLCLKS }
  If (Style And 4) <> 0 Then C[0] := C[0] Or 3;
  C[1] := LongInt(@PmwProc); C[2] := 0; C[3] := 0; C[4] := PmwInst; C[5] := 0;
  C[6] := XwLoadCursorA(0, 32512); C[7] := 0; C[8] := 0; C[9] := LongInt(@PmwZ2);
  WinRegisterClass := Ord(XwRegisterClassA(LongInt(@C)) <> 0);
End;

{ FCF_TITLEBAR 1, SYSMENU 2, SIZEBORDER 8, MINBUTTON 10h, MAXBUTTON 20h }
Function WinCreateStdWindow(HPar, Style, PFl, PCls, PTitle, CStyle, Hmod, Id, PClient : LongInt) : LongInt;
Var F, S, H : LongInt;
Begin
  F := 0;
  If PFl <> 0 Then F := PmwRdL(PFl);
  S := 0;
  If (F And 1) <> 0 Then S := S Or $00C00000;
  If (F And 2) <> 0 Then S := S Or $00080000;
  If (F And 8) <> 0 Then S := S Or $00040000;
  If (F And $10) <> 0 Then S := S Or $00020000;
  If (F And $20) <> 0 Then S := S Or $00010000;
  PmwStyle := S;
  PmwDummy := PmwPutZ(LongInt(@PmwZ2), PmwStr(PCls, -1));
  H := XwCreateWindowExA(0, LongInt(@PmwZ2), PmwPutZ(LongInt(@PmwZ), PmwWin(PmwStr(PTitle, -1))), S,
                         LongInt($80000000), 0, 320, 200, 0, 0, PmwInst, 0);
  PmwWnd := H;
  If PClient <> 0 Then PmwWrL(PClient, H);
  PmwUpdH;
  If (Style And LongInt($80000000)) <> 0 Then PmwDummy := XwShowWindow(H, 1);
  WinCreateStdWindow := H;
End;

Function WinDestroyWindow(H : LongInt) : LongInt;
Begin
  WinDestroyWindow := XwDestroyWindow(H);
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
  If PmwInPaint Then PmwDummy := XwEndPaint(PmwWnd, LongInt(@PmwPs));
  PmwInPaint := False;
  WinEndPaint := 1;
End;

Function WinGetPS(H : LongInt) : LongInt;
Begin
  WinGetPS := PmwSetup(XwGetDC(H));
End;

Function WinReleasePS(Hps : LongInt) : LongInt;
Begin
  WinReleasePS := XwReleaseDC(PmwWnd, Hps);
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
  PmwDummy := XwAdjustWindowRectEx(LongInt(@R), PmwStyle, Ord(PmwMenu <> 0), 0);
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
Var F : LongInt; R : Array[0..3] Of LongInt;
Begin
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

{ --- DOSCALLS --- }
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
{ Utilitaires                                                           }
{ ==================================================================== }

Type
  PByte = ^Byte;

Procedure WrB(A, V : LongInt);
Var Q : PByte;
Begin
  Q := Pointer(A);
  Q^ := V;
End;

Function RdB(A : LongInt) : LongInt;
Var Q : PByte;
Begin
  Q := Pointer(A);
  RdB := Q^;
End;

Procedure WrW(A, V : LongInt);
Begin
  WrB(A, V And 255);
  WrB(A + 1, (V Shr 8) And 255);
End;

Function RdL(A : LongInt) : LongInt;
Begin
  RdL := RdB(A) Or (RdB(A + 1) Shl 8) Or (RdB(A + 2) Shl 16) Or (RdB(A + 3) Shl 24);
End;

Procedure PutZ(A : LongInt; S : String);
Var K : LongInt;
Begin
  For K := 1 To Length(S) Do WrB(A + K - 1, Ord(S[K]));
  WrB(A + Length(S), 0);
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

Function Rnd(N : LongInt) : LongInt;
Begin
  Seed := (Seed * 1103515245 + 12345) And $7FFFFFFF;
  Rnd := (Seed Shr 8) Mod N;
End;


Function Ask(Text, Cap : String; Fl : LongInt) : LongInt;
Begin
  Ask := WinMessageBox(HWND_DESKTOP, Frame, Z(Text), Z2(Cap), 0, Fl Or MB_MOVEABLE);
End;

{ messages de plus de 255 caracteres (limite des chaines) : texte cumule
  dans LBuf par LAdd, puis affiche par LMsgBox }
Var
  LBuf : Array[0..4095] Of Byte;
  LLen : LongInt;

Procedure LClr;
Begin
  LLen := 0;
  LBuf[0] := 0;
End;

Procedure LAdd(S : String);
Var K : LongInt;
Begin
  For K := 1 To Length(S) Do
    If LLen < 4094 Then
    Begin
      LBuf[LLen] := Ord(S[K]);
      Inc(LLen);
    End;
  LBuf[LLen] := 0;
End;

Function LMsgBox(Cap : String; Fl : LongInt) : LongInt;
Begin
  LMsgBox := WinMessageBox(HWND_DESKTOP, Frame, LongInt(@LBuf), Z2(Cap), 0, Fl Or MB_MOVEABLE);
End;

Function Opp(S : LongInt) : LongInt;
Begin
  Opp := 3 - S;
End;

{ ==================================================================== }
{ Regles. Chaque joueur compte ses cases a sa facon : R = 1..24 est la   }
{ distance a la sortie (R = 25 : la barre ; R <= 0 : sorti).             }
{ ==================================================================== }

{ case reelle de la case relative R du joueur S }
Function Act(S, R : LongInt) : LongInt;
Begin
  If S = SH Then Act := R Else Act := 25 - R;
End;

Function BarIx(S : LongInt) : LongInt;
Begin
  If S = SH Then BarIx := IBarH Else BarIx := IBarC;
End;

Function OffIx(S : LongInt) : LongInt;
Begin
  If S = SH Then OffIx := IOffH Else OffIx := IOffC;
End;

{ pions du joueur S sur la case reelle P }
Function OwnP(Var B : TBg; S, P : LongInt) : LongInt;
Begin
  OwnP := 0;
  If (S = SH) And (B[P] > 0) Then OwnP := B[P];
  If (S = SC) And (B[P] < 0) Then OwnP := -B[P];
End;

{ pions de S sur sa case relative R (25 : la barre) }
Function Own(Var B : TBg; S, R : LongInt) : LongInt;
Begin
  If R = 25 Then Own := B[BarIx(S)]
  Else If (R < 1) Or (R > 24) Then Own := 0
  Else Own := OwnP(B, S, Act(S, R));
End;

Function OppAt(Var B : TBg; S, R : LongInt) : LongInt;
Begin
  OppAt := OwnP(B, Opp(S), Act(S, R));
End;

Function AllHome(Var B : TBg; S : LongInt) : Boolean;
Var R : LongInt;
Begin
  AllHome := False;
  If B[BarIx(S)] > 0 Then Exit;
  For R := 7 To 24 Do If Own(B, S, R) > 0 Then Exit;
  AllHome := True;
End;

{ le pion de la case R peut-il avancer de D ? }
Function CanMv(Var B : TBg; S, R, D : LongInt) : Boolean;
Var T, K : LongInt;
Begin
  CanMv := False;
  If Own(B, S, R) = 0 Then Exit;
  If (B[BarIx(S)] > 0) And (R <> 25) Then Exit;
  T := R - D;
  If T >= 1 Then
  Begin
    CanMv := OppAt(B, S, T) <= 1;
    Exit;
  End;
  If Not AllHome(B, S) Then Exit;
  If T < 0 Then
    For K := R + 1 To 6 Do If Own(B, S, K) > 0 Then Exit;
  CanMv := True;
End;

{ joue le pion ; resultat : True s'il a frappe un pion adverse }
Function DoMv(Var B : TBg; S, R, D : LongInt) : Boolean;
Var T, P : LongInt;
Begin
  DoMv := False;
  If R = 25 Then Dec(B[BarIx(S)])
  Else
  Begin
    P := Act(S, R);
    If S = SH Then Dec(B[P]) Else Inc(B[P]);
  End;
  T := R - D;
  If T <= 0 Then
  Begin
    Inc(B[OffIx(S)]);
    Exit;
  End;
  P := Act(S, T);
  If OwnP(B, Opp(S), P) = 1 Then
  Begin
    B[P] := 0;
    Inc(B[BarIx(Opp(S))]);
    DoMv := True;
  End;
  If S = SH Then Inc(B[P]) Else Dec(B[P]);
End;

Procedure DropDie(Var Src, Dst : TDc; I : LongInt);
Var K, N : LongInt;
Begin
  N := 0;
  For K := 0 To Src[4] - 1 Do
    If K <> I Then
    Begin
      Dst[N] := Src[K];
      Inc(N);
    End;
  Dst[4] := N;
End;

Function DieIx(Var D : TDc; V : LongInt) : LongInt;
Var K : LongInt;
Begin
  DieIx := -1;
  For K := D[4] - 1 DownTo 0 Do If D[K] = V Then DieIx := K;
End;

{ nombre maximal de des que S peut jouer }
Function MaxUse(Var B : TBg; S : LongInt; Var D : TDc) : LongInt;
Var I, R, V, Best : LongInt; T : TBg; Nd : TDc;
Begin
  Best := 0;
  I := 0;
  While (I < D[4]) And (Best < D[4]) Do
  Begin
    If (I = 0) Or (D[I] <> D[I - 1]) Then
    Begin
      R := 25;
      While (R >= 1) And (Best < D[4]) Do
      Begin
        If CanMv(B, S, R, D[I]) Then
        Begin
          T := B;
          BHit := DoMv(T, S, R, D[I]);
          DropDie(D, Nd, I);
          V := 1 + MaxUse(T, S, Nd);
          If V > Best Then Best := V;
        End;
        Dec(R);
      End;
    End;
    Inc(I);
  End;
  MaxUse := Best;
End;

{ le de le plus fort, si un seul de deux des differents peut etre joue }
Function HigherRule(Var B : TBg; S : LongInt; Var D : TDc; Mx : LongInt) : LongInt;
Var R, Hi : LongInt;
Begin
  HigherRule := 0;
  If (Mx <> 1) Or (D[4] <> 2) Or (D[0] = D[1]) Then Exit;
  Hi := D[0];
  If D[1] > Hi Then Hi := D[1];
  For R := 1 To 25 Do If CanMv(B, S, R, Hi) Then HigherRule := Hi;
End;

{ coup permis : le pion de R avance de V (en respectant les obligations) }
Function Legal(Var B : TBg; S : LongInt; Var D : TDc; Mx, R, V : LongInt) : Boolean;
Var I, H : LongInt; T : TBg; Nd : TDc;
Begin
  Legal := False;
  I := DieIx(D, V);
  If (I < 0) Or (Mx = 0) Then Exit;
  If Not CanMv(B, S, R, V) Then Exit;
  H := HigherRule(B, S, D, Mx);
  If (H <> 0) And (V <> H) Then Exit;
  T := B;
  BHit := DoMv(T, S, R, V);
  DropDie(D, Nd, I);
  Legal := 1 + MaxUse(T, S, Nd) = Mx;
End;

Function Pips(Var B : TBg; S : LongInt) : LongInt;
Var R, N : LongInt;
Begin
  N := B[BarIx(S)] * 25;
  For R := 1 To 24 Do N := N + Own(B, S, R) * R;
  Pips := N;
End;

{ ==================================================================== }
{ Ordinateur : evaluation de la position pour S                         }
{ ==================================================================== }

Function Eval(Var B : TBg; S : LongInt) : LongInt;
Var O, R, X, V, MaxS, MaxO, Dir, Ind, Dist, Run, BestRun, N, C : LongInt;
    OppX : Array[0..24] Of LongInt;
Begin
  O := Opp(S);
  V := (Pips(B, O) - Pips(B, S)) * 8;
  V := V + B[OffIx(S)] * 4;
  { le pion le plus en arriere de chacun }
  MaxS := 0;
  If B[BarIx(S)] > 0 Then MaxS := 25
  Else For R := 1 To 24 Do If Own(B, S, R) > 0 Then MaxS := R;
  MaxO := 0;
  If B[BarIx(O)] > 0 Then MaxO := 25
  Else For R := 1 To 24 Do If Own(B, O, R) > 0 Then MaxO := R;
  If MaxS <= 25 - MaxO Then
  Begin
    { course pure : plus de contact }
    Eval := V;
    Exit;
  End;
  { pions adverses vus dans les cases de S : X = 25 - case relative adverse }
  For X := 0 To 24 Do OppX[X] := 0;
  OppX[0] := B[BarIx(O)];
  For R := 1 To 24 Do OppX[25 - R] := Own(B, O, R);
  BestRun := 0; Run := 0;
  For R := 1 To 24 Do
  Begin
    N := Own(B, S, R);
    If N = 1 Then
    Begin
      { pion expose : coups directs (1 a 6) et indirects (7 a 12) }
      Dir := 0; Ind := 0;
      For X := 0 To R - 1 Do
        If OppX[X] > 0 Then
        Begin
          Dist := R - X;
          If Dist <= 6 Then Inc(Dir) Else If Dist <= 12 Then Inc(Ind);
        End;
      C := Dir * 4 + Ind;
      If C > 12 Then C := 12;
      V := V - C * (25 - R + 8) * 2;
    End;
    If N >= 2 Then
    Begin
      If R <= 6 Then V := V + 40
      Else If R = 7 Then V := V + 32
      Else If R <= 12 Then V := V + 14
      Else If R >= 18 Then V := V + 18
      Else V := V + 8;
      If N > 4 Then V := V - (N - 4) * 6;
      Inc(Run);
      If Run > BestRun Then BestRun := Run;
    End
    Else Run := 0;
  End;
  V := V + BestRun * BestRun * 6;
  V := V + B[BarIx(O)] * 40 - B[BarIx(S)] * 40;
  Eval := V;
End;

{ toutes les suites de coups (le plus de des possible) ; garde la
  meilleure (Normal) ou une au hasard (Facile) }
Procedure Gen(Var B : TBg; Var D : TDc; Depth, LastR : LongInt);
Var I, R, V, Lim, K : LongInt; T : TBg; Nd : TDc; Any : Boolean;
Begin
  Any := False;
  If Depth < CurMax Then
  Begin
    I := 0;
    While I < D[4] Do
    Begin
      If ((I = 0) Or (D[I] <> D[I - 1])) And ((Depth > 0) Or (HiReq = 0) Or (D[I] = HiReq)) Then
      Begin
        { doubles : sources dans l'ordre (evite les permutations) }
        Lim := 25;
        If (Roll1 = Roll2) And (LastR > 0) Then Lim := LastR;
        For R := Lim DownTo 1 Do
          If CanMv(B, SearchS, R, D[I]) Then
          Begin
            T := B;
            BHit := DoMv(T, SearchS, R, D[I]);
            DropDie(D, Nd, I);
            PathR[Depth] := R; PathD[Depth] := D[I];
            Any := True;
            Gen(T, Nd, Depth + 1, R);
          End;
      End;
      Inc(I);
    End;
  End;
  If Any Or (Depth < CurMax) Then Exit;
  Inc(NLeaf);
  If Level = 0 Then V := Rnd(1000) Else V := Eval(B, SearchS);
  If V > BestV Then
  Begin
    BestV := V; BestN := Depth;
    For K := 0 To Depth - 1 Do
    Begin
      BestR[K] := PathR[K]; BestD[K] := PathD[K];
    End;
  End;
End;

{ prepare les coups de S (file QR, QD) }
Procedure Think(S : LongInt);
Var K : LongInt;
Begin
  SearchS := S;
  BestV := -Inf; BestN := 0; NLeaf := 0;
  HiReq := HigherRule(Bd, S, Dc, CurMax);
  If CurMax > 0 Then Gen(Bd, Dc, 0, 0);
  NQ := BestN; IQ := 0;
  For K := 0 To NQ - 1 Do
  Begin
    QR[K] := BestR[K]; QD[K] := BestD[K];
  End;
End;

{ ==================================================================== }

Procedure FBar(X1, Y1, X2, Y2, C : LongInt);
Var Rc : Array[0..3] Of LongInt;
Begin
  If (X2 < X1) Or (Y2 < Y1) Then Exit;
  Rc[0] := X1; Rc[1] := CH - 1 - Y2; Rc[2] := X2 + 1; Rc[3] := CH - Y1;
  Dummy := WinFillRect(Hps, LongInt(@Rc), C);
End;

Procedure Edge(X1, Y1, X2, Y2, Lt, Dk : LongInt);
Begin
  FBar(X1, Y1, X2, Y1, Lt); FBar(X1, Y1, X1, Y2, Lt);
  FBar(X1, Y2, X2, Y2, Dk); FBar(X2, Y1, X2, Y2, Dk);
End;

Procedure OutTxt(X, Y : LongInt; S : String; Fg, Bg : LongInt);
Var Rc : Array[0..3] Of LongInt;
Begin
  If S = '' Then Exit;
  PutZ(LongInt(@TxtBuf), S);
  Rc[0] := X; Rc[1] := CH - Y - 16; Rc[2] := X + Length(S) * 8; Rc[3] := CH - Y;
  Dummy := WinDrawText(Hps, Length(S), LongInt(@TxtBuf), LongInt(@Rc), Fg, Bg, 0);
End;

{ texte agrandi deux fois (police du VGA) }
Procedure BigText(X, Y : LongInt; S : String; C, Bg : LongInt);
Var I, R, K, B, Run : LongInt;
Begin
  If FontH = 0 Then
  Begin
    OutTxt(X, Y + 8, S, C, Bg);
    Exit;
  End;
  For I := 1 To Length(S) Do
    For R := 0 To FontH - 1 Do
    Begin
      B := Font[Ord(S[I]) * FontH + R];
      K := 0;
      While K < 8 Do
        If (B And ($80 Shr K)) <> 0 Then
        Begin
          Run := K;
          While (K < 8) And ((B And ($80 Shr K)) <> 0) Do Inc(K);
          FBar(X + (I - 1) * 16 + Run * 2, Y + R * 2, X + (I - 1) * 16 + K * 2 - 1, Y + R * 2 + 1, C);
        End
        Else Inc(K);
    End;
End;

{ disque plein de rayon R centre en (X, Y) }
Procedure Disc(X, Y, R, C : LongInt);
Var Dy, W, Rr : LongInt;
Begin
  Rr := R * R + R;
  For Dy := -R To R Do
  Begin
    W := 0;
    While (W + 1) * (W + 1) + Dy * Dy <= Rr Do Inc(W);
    FBar(X - W, Y + Dy, X + W, Y + Dy, C);
  End;
End;

{ ==================================================================== }
{ Plateau                                                               }
{ ==================================================================== }

Function PtX(P : LongInt) : LongInt;
Begin
  If P >= 19 Then PtX := FR + (P - 19) * PtW
  Else If P >= 13 Then PtX := FL + (P - 13) * PtW
  Else If P >= 7 Then PtX := FL + (12 - P) * PtW
  Else PtX := FR + (6 - P) * PtW;
End;

{ pion (blanc ou noir) centre en (X, Y) ; Ring : anneau jaune (choisi) }
Procedure Checker(X, Y, S : LongInt; Ring : Boolean);
Begin
  If Ring Then Disc(X, Y, Rad + 2, CLR_YELLOW)
  Else Disc(X + 1, Y + 1, Rad, CLR_BLACK);
  Disc(X, Y, Rad, CLR_BLACK);
  If S = SH Then
  Begin
    Disc(X, Y, Rad - 1, CLR_PALEGRAY);
    Disc(X - 1, Y - 1, Rad - 3, CLR_WHITE);
    Disc(X, Y, 4, CLR_PALEGRAY);
  End
  Else
  Begin
    Disc(X, Y, Rad - 1, CLR_DARKGRAY);
    Disc(X + 1, Y + 1, Rad - 3, CLR_BLACK);
    Disc(X, Y, 4, CLR_DARKGRAY);
  End;
End;

{ etat affiche d'une case (pour ne redessiner que ce qui change) }
Function DestOf(S, P : LongInt) : Boolean;
Begin
  DestOf := DestA[P] <> 0;
End;

Function PtSig(P : LongInt) : LongInt;
Var F, K : LongInt;
Begin
  F := 0;
  If (Sel > 0) And (Sel <= 24) And (Sel = P) Then F := F Or 2;
  If DestOf(SH, P) Then F := F Or 1;
  For K := 0 To NLast - 1 Do If LastTo[K] = P Then F := F Or 4;
  PtSig := (Bd[P] + 20) * 8 + F;
End;

Procedure DrawPoint(P : LongInt);
Var X, I, W, C, N, K, Y, Cx, S, F, Y1, Y2 : LongInt; T : String;
Begin
  F := PtSig(P) Mod 8;
  X := PtX(P); Cx := X + PtW Div 2;
  If P >= 13 Then
  Begin
    Y1 := FT; Y2 := MidY - 18;
  End
  Else
  Begin
    Y1 := MidY + 19; Y2 := FB;
  End;
  FBar(X, Y1, X + PtW - 1, Y2, CLR_DARKGREEN);
  If P Mod 2 = 0 Then C := CLR_DARKRED Else C := CLR_PALEGRAY;
  For I := 0 To PtH - 1 Do
  Begin
    W := (PtW Div 2 - 1) * (PtH - I) Div PtH;
    If P >= 13 Then Y := FT + I Else Y := FB - I;
    FBar(Cx - W, Y, Cx + W - 1, Y, C);
  End;
  N := Abs(Bd[P]);
  If Bd[P] > 0 Then S := SH Else S := SC;
  For K := 0 To N - 1 Do
    If K < 5 Then
    Begin
      If P >= 13 Then Y := FT + Rad + 1 + K * 27 Else Y := FB - Rad - 1 - K * 27;
      Checker(Cx, Y, S, ((F And 2) <> 0) And ((K = N - 1) Or (K = 4)));
      If (K = 4) And (N > 5) Then
      Begin
        T := IStr(N);
        If S = SH Then OutTxt(Cx - Length(T) * 4, Y - 8, T, CLR_BLACK, CLR_WHITE)
        Else OutTxt(Cx - Length(T) * 4, Y - 8, T, CLR_WHITE, CLR_BLACK);
      End;
    End;
  If P >= 13 Then Y := FT + PtH + 6 Else Y := FB - PtH - 6;
  If (F And 1) <> 0 Then
  Begin
    Disc(Cx, Y, 5, CLR_BLACK);
    Disc(Cx, Y, 4, CLR_YELLOW);
  End
  Else If (F And 4) <> 0 Then Disc(Cx, Y, 3, CLR_CYAN);
End;

Function BarSig : LongInt;
Begin
  If Sel = 25 Then BarSig := Bd[IBarH] * 64 + Bd[IBarC] * 2 + 1
  Else BarSig := Bd[IBarH] * 64 + Bd[IBarC] * 2;
End;

Procedure DrawBar;
Var K, Y, Cx : LongInt;
Begin
  FBar(BarX, FT, BarX + PtW - 1, FB, CLR_BROWN);
  FBar(BarX, FT, BarX, FB, CLR_BLACK);
  FBar(BarX + PtW - 1, FT, BarX + PtW - 1, FB, CLR_BLACK);
  Cx := BarX + PtW Div 2;
  For K := 0 To Bd[IBarH] - 1 Do
    If K < 4 Then
    Begin
      Y := MidY - 20 - K * 27;
      Checker(Cx, Y, SH, (Sel = 25) And (K = Bd[IBarH] - 1));
    End;
  If Bd[IBarH] > 1 Then OutTxt(Cx - 4, MidY - 28, IStr(Bd[IBarH]), CLR_BLACK, CLR_WHITE);
  For K := 0 To Bd[IBarC] - 1 Do
    If K < 4 Then
    Begin
      Y := MidY + 20 + K * 27;
      Checker(Cx, Y, SC, False);
    End;
  If Bd[IBarC] > 1 Then OutTxt(Cx - 4, MidY + 12, IStr(Bd[IBarC]), CLR_WHITE, CLR_BLACK);
End;

Function TraySig : LongInt;
Begin
  If DestOf(SH, 0) Then TraySig := Bd[IOffH] * 64 + Bd[IOffC] * 2 + 1
  Else TraySig := Bd[IOffH] * 64 + Bd[IOffC] * 2;
End;

{ plateau de sortie : pions sortis vus de profil }
Procedure DrawTray;
Var K, Y : LongInt;
Begin
  FBar(TrayX, FT, TrayX + 33, FB, CLR_DARKGREEN);
  FBar(TrayX, MidY - 1, TrayX + 33, MidY, CLR_BROWN);
  For K := 0 To Bd[IOffC] - 1 Do
  Begin
    Y := FT + 2 + K * 8;
    FBar(TrayX + 3, Y, TrayX + 30, Y + 6, CLR_BLACK);
    FBar(TrayX + 4, Y + 1, TrayX + 29, Y + 2, CLR_DARKGRAY);
  End;
  For K := 0 To Bd[IOffH] - 1 Do
  Begin
    Y := FB - 8 - K * 8;
    FBar(TrayX + 3, Y, TrayX + 30, Y + 6, CLR_BLACK);
    FBar(TrayX + 4, Y + 1, TrayX + 29, Y + 5, CLR_WHITE);
    FBar(TrayX + 4, Y + 5, TrayX + 29, Y + 5, CLR_PALEGRAY);
  End;
  If DestOf(SH, 0) Then
  Begin
    Edge(TrayX, MidY + 2, TrayX + 33, FB, CLR_YELLOW, CLR_YELLOW);
    Edge(TrayX + 1, MidY + 3, TrayX + 32, FB - 1, CLR_YELLOW, CLR_YELLOW);
  End;
End;

{ un de (V points) ; Used : deja joue (grise) }
Procedure Die(X, Y, V : LongInt; Used : Boolean);
Var Bg, Fg, C : LongInt;
Begin
  If Used Then
  Begin
    Bg := CLR_PALEGRAY; Fg := CLR_DARKGRAY;
  End
  Else
  Begin
    Bg := CLR_WHITE; Fg := CLR_BLACK;
  End;
  FBar(X + 2, Y + 2, X + 29, Y + 29, CLR_BLACK);
  FBar(X + 1, Y, X + 26, Y + 27, Bg);
  FBar(X, Y + 1, X + 27, Y + 26, Bg);
  Edge(X, Y + 1, X + 27, Y + 26, Bg, CLR_DARKGRAY);
  C := 14;
  If (V = 1) Or (V = 3) Or (V = 5) Then Disc(X + C, Y + C, 2, Fg);
  If V >= 2 Then
  Begin
    Disc(X + C - 7, Y + C - 7, 2, Fg); Disc(X + C + 7, Y + C + 7, 2, Fg);
  End;
  If V >= 4 Then
  Begin
    Disc(X + C + 7, Y + C - 7, 2, Fg); Disc(X + C - 7, Y + C + 7, 2, Fg);
  End;
  If V = 6 Then
  Begin
    Disc(X + C - 7, Y + C, 2, Fg); Disc(X + C + 7, Y + C, 2, Fg);
  End;
End;

Function DiceSig(Half : LongInt) : LongInt;
Var K, V : LongInt;
Begin
  V := Half * 7 + Turn * 3 + Phase + Over * 5;
  V := V * 8 + Roll1; V := V * 8 + Roll2; V := V * 8 + Dc[4];
  For K := 0 To Dc[4] - 1 Do V := V * 8 + Dc[K];
  DiceSig := V;
End;

{ des au milieu de la moitie Half (0 gauche : ordinateur ; 1 droite : vous) }
Procedure DrawDice(Half : LongInt);
Var X0, N, K, X, Y : LongInt; Used : Boolean; S : String;
Begin
  If Half = 0 Then X0 := FL Else X0 := FR;
  FBar(X0, MidY - 17, X0 + 6 * PtW - 1, MidY + 18, CLR_DARKGREEN);
  Y := MidY - 14;
  If (Over <> 0) Or (Turn = 0) Then Exit;
  If (Half = 1) <> (Turn = SH) Then Exit;
  If Phase = 0 Then
  Begin
    If (Turn = SH) And (AutoAll = 0) Then
    Begin
      S := 'Lancez les d' + Chr(130) + 's';
      OutTxt(X0 + (6 * PtW - Length(S) * 8) Div 2, MidY - 8, S, CLR_YELLOW, CLR_DARKGREEN);
    End;
    Exit;
  End;
  If Roll1 = Roll2 Then N := 4 Else N := 2;
  X := X0 + (6 * PtW - N * 36 + 6) Div 2;
  For K := 0 To N - 1 Do
  Begin
    If N = 4 Then Used := K < 4 - Dc[4]
    Else If K = 0 Then Used := DieIx(Dc, Roll1) < 0
    Else Used := DieIx(Dc, Roll2) < 0;
    If (N = 2) And (K = 1) Then Die(X + K * 36, Y, Roll2, Used) Else Die(X + K * 36, Y, Roll1, Used);
  End;
End;

{ cadre en bois avec les numeros des cases (vus des blancs) }
Procedure DrawFrame;
Var P, X : LongInt; S : String;
Begin
  FBar(BdL, BdT, BdR, BdB, CLR_BROWN);
  Edge(BdL, BdT, BdR, BdB, CLR_YELLOW, CLR_BLACK);
  Edge(FL - 1, FT - 1, FL + 6 * PtW, FB + 1, CLR_BLACK, CLR_YELLOW);
  Edge(FR - 1, FT - 1, FR + 6 * PtW, FB + 1, CLR_BLACK, CLR_YELLOW);
  Edge(TrayX - 1, FT - 1, TrayX + 34, FB + 1, CLR_BLACK, CLR_YELLOW);
  For P := 1 To 24 Do
  Begin
    S := IStr(P);
    X := PtX(P) + (PtW - Length(S) * 8) Div 2;
    If P >= 13 Then OutTxt(X, BdT + 1, S, CLR_YELLOW, CLR_BROWN)
    Else OutTxt(X, FB + 1, S, CLR_YELLOW, CLR_BROWN);
  End;
End;

{ ==================================================================== }
{ Panneau                                                               }
{ ==================================================================== }

Procedure Button(X, Y, W, H : LongInt; S : String; On : Boolean);
Begin
  FBar(X, Y, X + W - 1, Y + H - 1, CLR_PALEGRAY);
  Edge(X, Y, X + W - 1, Y + H - 1, CLR_WHITE, CLR_BLACK);
  Edge(X + 1, Y + 1, X + W - 2, Y + H - 2, CLR_PALEGRAY, CLR_DARKGRAY);
  If On Then OutTxt(X + (W - Length(S) * 8) Div 2, Y + (H - 16) Div 2, S, CLR_BLACK, CLR_PALEGRAY)
  Else OutTxt(X + (W - Length(S) * 8) Div 2, Y + (H - 16) Div 2, S, CLR_DARKGRAY, CLR_PALEGRAY);
End;

Function CanRoll : Boolean;
Begin
  CanRoll := (Over = 0) And (Turn = SH) And (Phase = 0) And (AutoAll = 0);
End;

Function BoxSig(S : LongInt) : LongInt;
Var V : LongInt;
Begin
  V := Pips(Bd, S) * 32 + Bd[OffIx(S)] * 2;
  If (Turn = S) And (Over = 0) Then Inc(V);
  BoxSig := V;
End;

Procedure PlayerBox(Y, S : LongInt);
Begin
  FBar(PnX, Y, PnX + PW - 1, Y + 54, CLR_WHITE);
  Edge(PnX, Y, PnX + PW - 1, Y + 54, CLR_DARKGRAY, CLR_WHITE);
  If (Turn = S) And (Over = 0) Then
  Begin
    Edge(PnX + 1, Y + 1, PnX + PW - 2, Y + 53, CLR_BLUE, CLR_BLUE);
    Edge(PnX + 2, Y + 2, PnX + PW - 3, Y + 52, CLR_BLUE, CLR_BLUE);
  End;
  Checker(PnX + 20, Y + 27, S, False);
  If S = SH Then OutTxt(PnX + 40, Y + 4, 'Vous', CLR_BLACK, CLR_WHITE)
  Else OutTxt(PnX + 40, Y + 4, 'Ordinateur', CLR_BLACK, CLR_WHITE);
  OutTxt(PnX + 40, Y + 20, 'Course : ' + IStr(Pips(Bd, S)), CLR_DARKBLUE, CLR_WHITE);
  OutTxt(PnX + 40, Y + 36, 'Sortis : ' + IStr(Bd[OffIx(S)]), CLR_DARKBLUE, CLR_WHITE);
End;

Function MiscSig : LongInt;
Var V : LongInt;
Begin
  V := WinsH * 1000 + WinsC * 10 + Level * 2;
  If CanRoll Then Inc(V);
  MiscSig := V;
End;

Procedure DrawMisc;
Var S : String;
Begin
  FBar(PnX, 156, PnX + PW - 1, 211, CLR_PALEGRAY);
  OutTxt(PnX, 156, 'Parties gagn' + Chr(130) + 'es', CLR_BLACK, CLR_PALEGRAY);
  S := 'Vous ' + IStr(WinsH) + ' - Ordi ' + IStr(WinsC);
  OutTxt(PnX, 174, S, CLR_DARKBLUE, CLR_PALEGRAY);
  If Level = 0 Then S := 'Niveau : Facile' Else S := 'Niveau : Normal';
  OutTxt(PnX, 194, S, CLR_BLACK, CLR_PALEGRAY);
  Button(PnX, 222, PW, 30, 'Lancer les d' + Chr(130) + 's', CanRoll);
End;

Procedure DrawStatus;
Begin
  FBar(0, CH - 22, CW - 1, CH - 1, CLR_PALEGRAY);
  Edge(2, CH - 21, CW - 3, CH - 2, CLR_DARKGRAY, CLR_WHITE);
  OutTxt(8, CH - 19, Msg, CLR_BLACK, CLR_PALEGRAY);
  LMsg := Msg;
End;

{ redessine tout ce dont l'etat a change }
Procedure SyncAll;
Var P, V : LongInt;
Begin
  For P := 1 To 24 Do
  Begin
    V := PtSig(P);
    If V <> ShownSig[P] Then
    Begin
      DrawPoint(P);
      ShownSig[P] := V;
    End;
  End;
  V := BarSig;
  If V <> ShownSig[25] Then Begin DrawBar; ShownSig[25] := V; End;
  V := TraySig;
  If V <> ShownSig[26] Then Begin DrawTray; ShownSig[26] := V; End;
  V := DiceSig(0);
  If V <> ShownSig[27] Then Begin DrawDice(0); ShownSig[27] := V; End;
  V := DiceSig(1);
  If V <> ShownSig[28] Then Begin DrawDice(1); ShownSig[28] := V; End;
  V := BoxSig(SH);
  If V <> ShownSig[29] Then Begin PlayerBox(32, SH); ShownSig[29] := V; End;
  V := BoxSig(SC);
  If V <> ShownSig[30] Then Begin PlayerBox(94, SC); ShownSig[30] := V; End;
  V := MiscSig;
  If V <> ShownSig[31] Then Begin DrawMisc; ShownSig[31] := V; End;
  If Msg <> LMsg Then DrawStatus;
End;

Procedure Sync;
Begin
  If Client = 0 Then Exit;
  Hps := WinGetPS(Client);
  If Hps = 0 Then Exit;
  SyncAll;
  Dummy := WinReleasePS(Hps);
End;

Procedure PaintAll(H : LongInt);
Var K : LongInt;
Begin
  Hps := WinBeginPaint(H, 0, 0);
  FBar(0, 0, CW - 1, CH - 1, CLR_PALEGRAY);
  DrawFrame;
  FBar(FL, MidY - 17, FL + 6 * PtW - 1, MidY + 18, CLR_DARKGREEN);
  FBar(FR, MidY - 17, FR + 6 * PtW - 1, MidY + 18, CLR_DARKGREEN);
  OutTxt(PnX + (PW - 80) Div 2, 10, 'BACKGAMMON', CLR_DARKBLUE, CLR_PALEGRAY);
  FBar(PnX + (PW - 80) Div 2, 26, PnX + (PW - 80) Div 2 + 79, 26, CLR_DARKBLUE);
  Button(PnX, 258, PW, 30, 'Annuler', True);
  Button(PnX, 294, PW, 30, 'Nouvelle partie', True);
  For K := 0 To 40 Do ShownSig[K] := -1;
  DrawStatus;
  SyncAll;
  Dummy := WinEndPaint(Hps);
End;

Procedure Redraw;
Begin
  Dummy := WinInvalidateRect(Client, 0, 0);
End;

{ ==================================================================== }
{ Partie                                                                }
{ ==================================================================== }

Procedure SetMark(Id : LongInt; On : Boolean);
Var M : LongInt;
Begin
  M := WinWindowFromID(Frame, $8005);
  If M = 0 Then Exit;
  If On Then Dummy := WinSendMsg(M, MM_SETITEMATTR, Id Or $10000, MIA_CHECKED Or (MIA_CHECKED Shl 16))
  Else Dummy := WinSendMsg(M, MM_SETITEMATTR, Id Or $10000, MIA_CHECKED);
End;

Procedure SetMarks;
Begin
  SetMark(CM_EASY, Level = 0); SetMark(CM_NORMAL, Level = 1);
End;

Function HumanMoving : Boolean;
Begin
  HumanMoving := (Over = 0) And (Turn = SH) And (Phase = 1) And (AutoAll = 0);
End;

{ cases d'arrivee permises du pion choisi (le plus petit de qui y mene) }
Procedure CalcDest;
Var K, V, T : LongInt;
Begin
  For K := 0 To 25 Do DestA[K] := 0;
  If (Sel <= 0) Or Not HumanMoving Then Exit;
  For K := Dc[4] - 1 DownTo 0 Do
  Begin
    V := Dc[K];
    If Legal(Bd, SH, Dc, CurMax, Sel, V) Then
    Begin
      T := Sel - V;
      If T < 0 Then T := 0;
      If DestA[T] = 0 Then DestA[T] := V;
    End;
  End;
End;

Function HasMoves(R : LongInt) : Boolean;
Var K : LongInt;
Begin
  HasMoves := False;
  For K := 0 To Dc[4] - 1 Do
    If Legal(Bd, SH, Dc, CurMax, R, Dc[K]) Then HasMoves := True;
End;

Procedure SetDice(A, B : LongInt);
Begin
  If A >= B Then Begin Roll1 := A; Roll2 := B; End Else Begin Roll1 := B; Roll2 := A; End;
  If A = B Then
  Begin
    Dc[0] := A; Dc[1] := A; Dc[2] := A; Dc[3] := A; Dc[4] := 4;
  End
  Else
  Begin
    Dc[0] := Roll1; Dc[1] := Roll2; Dc[4] := 2;
  End;
  CurMax := MaxUse(Bd, Turn, Dc);
  TurnB := Bd; TurnDc := Dc;
  Phase := 1;
End;

Function DiceText : String;
Begin
  If Roll1 = Roll2 Then DiceText := 'double ' + IStr(Roll1)
  Else DiceText := IStr(Roll1) + ' et ' + IStr(Roll2);
End;

Procedure StartTurn(S : LongInt);
Var K : LongInt;
Begin
  Turn := S; Phase := 0; Sel := 0;
  For K := 0 To 25 Do DestA[K] := 0;
  If (S = SC) Or (AutoAll <> 0) Then Wait := 2
  Else
  Begin
    If CurMax = 0 Then Msg := 'L''ordinateur ne peut pas jouer (' + DiceText + ').'
    Else
    Begin
      Msg := 'L''ordinateur a jou' + Chr(130) + ' ' + DiceText;
      If CpuHit Then Msg := Msg + ' et frapp' + Chr(130) + ' un pion';
      Msg := Msg + '.';
    End;
    Msg := Msg + ' A vous : lancez les d' + Chr(130) + 's.';
  End;
End;

Procedure NewGame;
Var K, A, B : LongInt;
Begin
  For K := 0 To 28 Do Bd[K] := 0;
  Bd[24] := 2; Bd[13] := 5; Bd[8] := 3; Bd[6] := 5;
  Bd[1] := -2; Bd[12] := -5; Bd[17] := -3; Bd[19] := -5;
  Over := 0; Sel := 0; NLast := 0; Wait := 0; NQ := 0; IQ := 0;
  For K := 0 To 25 Do DestA[K] := 0;
  { lancer d'ouverture : un de chacun, le plus fort commence avec les deux }
  Repeat
    A := 1 + Rnd(6); B := 1 + Rnd(6);
  Until A <> B;
  Msg := 'Ouverture : vous ' + IStr(A) + ', ordinateur ' + IStr(B) + '. ';
  If A > B Then
  Begin
    Turn := SH;
    SetDice(A, B);
    If AutoAll = 0 Then
      Msg := Msg + 'Vous commencez : cliquez un pion blanc.'
    Else
    Begin
      Think(SH);
      Wait := 2;
    End;
  End
  Else
  Begin
    Turn := SC;
    SetDice(A, B);
    Msg := Msg + 'L''ordinateur commence.';
    Think(SC);
    Wait := 3;
  End;
  Redraw;
End;

Procedure GameOver(S : LongInt);
Var L, Pts, R : LongInt; T : String;
Begin
  Over := 1; Sel := 0;
  L := Opp(S);
  Pts := 1;
  If Bd[OffIx(L)] = 0 Then
  Begin
    Pts := 2;
    If Bd[BarIx(L)] > 0 Then Pts := 3;
    For R := 19 To 24 Do If Own(Bd, L, R) > 0 Then Pts := 3;
  End;
  If S = SH Then WinsH := WinsH + Pts Else WinsC := WinsC + Pts;
  If S = SH Then T := 'Vous gagnez' Else T := 'L''ordinateur gagne';
  If Pts = 2 Then T := T + ' par gammon (2 points)'
  Else If Pts = 3 Then T := T + ' par backgammon (3 points)'
  Else T := T + ' (1 point)';
  Msg := T + ' !  F2 : nouvelle partie.';
  Wait := 0;
  Sync;
  If AutoAll = 0 Then
    If Ask(T + ' !' + Chr(10) + 'Parties : vous ' + IStr(WinsH) + ', l''ordinateur ' + IStr(WinsC) + '.' +
           Chr(10) + Chr(10) + 'Une nouvelle partie ?', 'Backgammon', MB_YESNO Or MB_QUERY) = MBID_YES Then
      NewGame;
End;

Procedure HumanRoll;
Begin
  If Not CanRoll Then
  Begin
    Dummy := WinAlarm(HWND_DESKTOP, 0);
    Exit;
  End;
  SetDice(1 + Rnd(6), 1 + Rnd(6));
  If CurMax = 0 Then
  Begin
    Msg := 'Vous avez obtenu ' + DiceText + ' : aucun coup possible, vous passez votre tour.';
    Phase := 2; Wait := 5;
  End
  Else
  Begin
    Msg := 'Vous avez obtenu ' + DiceText + ' : cliquez un pion blanc, puis sa case d''arriv' + Chr(130) + 'e.';
    If Bd[IBarH] > 0 Then
    Begin
      Sel := 25;
      Msg := 'Vous avez obtenu ' + DiceText + ' : entrez d''abord votre pion de la barre.';
    End;
    CalcDest;
  End;
  Sync;
End;

Procedure HumanMove(R, V : LongInt);
Var I : LongInt;
Begin
  If Not Legal(Bd, SH, Dc, CurMax, R, V) Then
  Begin
    Dummy := WinAlarm(HWND_DESKTOP, 0);
    Exit;
  End;
  BHit := DoMv(Bd, SH, R, V);
  I := DieIx(Dc, V);
  DropDie(Dc, Dc, I);
  Dec(CurMax);
  Sel := 0;
  If R = 25 Then Msg := 'Pion entr' + Chr(130) + ' en ' + IStr(R - V) + '.'
  Else If R - V <= 0 Then Msg := 'Pion sorti.'
  Else Msg := 'Pion jou' + Chr(130) + ' de ' + IStr(R) + ' ' + Chr(133) + ' ' + IStr(R - V) + '.';
  If BHit Then Msg := 'Pion noir frapp' + Chr(130) + ' en ' + IStr(R - V) + ' !';
  If Bd[IOffH] = 15 Then
  Begin
    GameOver(SH);
    Exit;
  End;
  If (Dc[4] = 0) Or (CurMax <= 0) Then
  Begin
    Phase := 2; Wait := 3;
    Msg := Msg + ' Fin de votre tour (Ctrl+Z : annuler).';
  End
  Else If Bd[IBarH] > 0 Then Sel := 25;
  CalcDest;
  Sync;
End;

Procedure Undo;
Begin
  If (Over <> 0) Or (Turn <> SH) Or (Phase = 0) Or (AutoAll <> 0) Then
  Begin
    Dummy := WinAlarm(HWND_DESKTOP, 0);
    Exit;
  End;
  Bd := TurnB; Dc := TurnDc;
  CurMax := MaxUse(Bd, SH, Dc);
  Phase := 1; Wait := 0; Sel := 0;
  If Bd[IBarH] > 0 Then Sel := 25;
  CalcDest;
  Msg := 'Pions du tour remis en place : rejouez ' + DiceText + '.';
  Sync;
End;

{ un pas de l'ordinateur (ou des deux joueurs en /AUTO) }
Procedure CpuStep;
Var R, V, T : LongInt; Who : String;
Begin
  If Turn = SC Then Who := 'L''ordinateur' Else Who := 'Les blancs';
  If Phase = 0 Then
  Begin
    SetDice(1 + Rnd(6), 1 + Rnd(6));
    If Turn = SC Then
    Begin
      NLast := 0; CpuHit := False;
    End;
    If CurMax = 0 Then
    Begin
      Msg := Who + ' a obtenu ' + DiceText + ' et ne peut pas jouer.';
      Phase := 2; Wait := 4;
    End
    Else
    Begin
      Msg := Who + ' a obtenu ' + DiceText + '.';
      Think(Turn);
      Wait := 2;
    End;
    Exit;
  End;
  If Phase = 1 Then
  Begin
    If IQ < NQ Then
    Begin
      R := QR[IQ]; V := QD[IQ];
      Inc(IQ);
      If Not CanMv(Bd, Turn, R, V) Then Exit;
      BHit := DoMv(Bd, Turn, R, V);
      DropDie(Dc, Dc, DieIx(Dc, V));
      T := R - V;
      If (Turn = SC) And (T >= 1) And (NLast < 4) Then
      Begin
        LastTo[NLast] := Act(SC, T);
        Inc(NLast);
      End;
      If BHit Then
      Begin
        CpuHit := Turn = SC;
        If Turn = SC Then Msg := 'L''ordinateur frappe votre pion : il va sur la barre !'
        Else Msg := 'Les blancs frappent un pion noir !';
      End;
      If Bd[OffIx(Turn)] = 15 Then
      Begin
        GameOver(Turn);
        Exit;
      End;
      Wait := 1;
    End;
    If IQ >= NQ Then
    Begin
      Phase := 2; Wait := 2;
    End;
    Exit;
  End;
  StartTurn(Opp(Turn));
End;

Procedure TimerTick;
Begin
  If Over <> 0 Then
  Begin
    If AutoAll <> 0 Then
    Begin
      Inc(Wait);
      If Wait > 8 Then NewGame;
    End;
    Exit;
  End;
  If Wait > 0 Then
  Begin
    Dec(Wait);
    Exit;
  End;
  If (Turn = SC) Or (AutoAll <> 0) Then CpuStep
  Else If Phase = 2 Then StartTurn(SC);
  Sync;
End;

Procedure SetLevel(L : LongInt);
Begin
  Level := L;
  SetMarks;
  Sync;
End;

Procedure Command(Id : LongInt);
Begin
  Case Id Of
    CM_NEW : NewGame;
    CM_UNDO : Undo;
    CM_ROLL : HumanRoll;
    CM_EASY : SetLevel(0);
    CM_NORMAL : SetLevel(1);
    CM_QUIT : Dummy := WinPostMsg(Client, WM_CLOSE, 0, 0);
    CM_RULES : Begin
      LClr;
      LAdd('' + 'Vous avez les pions blancs et les menez de la case 24 vers votre jan ' + 'int' + Chr(130) +
           'rieur (cases 1 ' + Chr(133) + ' 6, en bas ' + Chr(133) + ' droite), puis les sortez. Chaque d' +
           Chr(130) + ' fait avancer un pion ');
      LAdd('' + 'd''autant de cases (un double se joue quatre fois) ; il faut jouer le plus de ' + 'd' +
           Chr(130) + 's possible. On ne peut pas aller sur une case tenue par deux ' +
           'pions adverses ou plus ; un pion adverse seul est frapp' + Chr(130));
      LAdd('' + ' et va sur la barre, d''o' + Chr(151) + ' il doit rentrer avant tout autre coup. ' +
           'On sort ses pions quand ils sont tous dans le jan int' + Chr(130) + 'rieur. ' + 'Le premier ' +
           Chr(133) + ' tout sortir gagne (gammon, backgammon : 2 ou 3 points).' + Chr(10) + Chr(10));
      LAdd('' + 'Souris : Lancer les d' + Chr(130) + 's, puis un pion blanc et sa case ' + 'd''arriv' + Chr(130) +
           'e (point jaune). Clavier : Espace (lancer), ' + 'Ctrl+Z (annuler le tour), ' + Chr(144) +
           'chap, F2 (nouvelle partie).');
      Dummy := LMsgBox('Backgammon - R' + Chr(138) + 'gles', MB_OK Or MB_INFORMATION);
    End;
    CM_ABOUT : Dummy := Ask('Backgammon pour OS/2-0 (Presentation Manager), port' + Chr(130) + ' du ' +
                            'prototype BACKGAM.PAS de 7iles, avec les r' + Chr(138) + 'gles compl' + Chr(138) +
                            'tes et un adversaire qui ' + Chr(130) + 'value toutes ses suites de coups.' +
                            Chr(10) + 'Programme ' + Chr(130) + 'crit en Pascal et compil' + Chr(130) +
                            ' par OS2PC.', 'A propos de Backgammon', MB_OK Or MB_INFORMATION);
  End;
End;

{ ==================================================================== }
{ Souris et clavier                                                     }
{ ==================================================================== }

{ case visee : 1..24, 25 (barre), 0 (sortie), -1 (rien) }
Function Target(X, Y : LongInt) : LongInt;
Var C : LongInt;
Begin
  Target := -1;
  If (Y < FT) Or (Y > FB) Then Exit;
  If (X >= BarX) And (X < BarX + PtW) Then Begin Target := 25; Exit; End;
  If (X >= TrayX) And (X < TrayX + 34) Then Begin Target := 0; Exit; End;
  If (X >= FL) And (X < FL + 6 * PtW) Then
  Begin
    C := (X - FL) Div PtW;
    If Y < MidY Then Target := 13 + C Else Target := 12 - C;
  End;
  If (X >= FR) And (X < FR + 6 * PtW) Then
  Begin
    C := (X - FR) Div PtW;
    If Y < MidY Then Target := 19 + C Else Target := 6 - C;
  End;
End;

Procedure BoardClick(T : LongInt);
Begin
  If CanRoll Then
  Begin
    HumanRoll;
    Exit;
  End;
  If Not HumanMoving Then Exit;
  If T < 0 Then Exit;
  If (Sel > 0) And (T = Sel) Then
  Begin
    Sel := 0;
    CalcDest;
    Sync;
    Exit;
  End;
  If (Sel > 0) And (T <= 24) And (DestA[T] <> 0) Then
  Begin
    HumanMove(Sel, DestA[T]);
    Exit;
  End;
  If (T >= 1) And (Own(Bd, SH, T) > 0) Then
  Begin
    If (Bd[IBarH] > 0) And (T <> 25) Then
    Begin
      Dummy := WinAlarm(HWND_DESKTOP, 0);
      Msg := 'Entrez d''abord votre pion de la barre.';
      Sel := 25;
    End
    Else If HasMoves(T) Then
    Begin
      Sel := T;
      Msg := 'Cliquez la case d''arriv' + Chr(130) + 'e (point jaune) ou la sortie.';
    End
    Else
    Begin
      Dummy := WinAlarm(HWND_DESKTOP, 0);
      Msg := 'Ce pion ne peut pas jouer avec ces d' + Chr(130) + 's.';
    End;
    CalcDest;
    Sync;
    Exit;
  End;
  Dummy := WinAlarm(HWND_DESKTOP, 0);
End;

Procedure Click(Mx, My : LongInt);
Var X, Y : LongInt;
Begin
  X := Mx; Y := CH - 1 - My;
  If (X >= BdL) And (X <= BdR) And (Y >= BdT) And (Y <= BdB) Then
  Begin
    BoardClick(Target(X, Y));
    Exit;
  End;
  If (X >= PnX) And (X < PnX + PW) Then
  Begin
    If (Y >= 222) And (Y < 252) Then HumanRoll
    Else If (Y >= 258) And (Y < 288) Then Undo
    Else If (Y >= 294) And (Y < 324) Then NewGame;
  End;
End;

Function KeyChar(Mp1, Mp2 : LongInt) : Boolean;
Var Fl, Ch, Vk : LongInt;
Begin
  KeyChar := True;
  Fl := Lo16(Mp1); Ch := Lo16(Mp2) And 255; Vk := Hi16(Mp2);
  If (Fl And KC_KEYUP) <> 0 Then
  Begin
    KeyChar := False;
    Exit;
  End;
  If (Fl And KC_CTRL) <> 0 Then
  Begin
    If (Ch = 26) Or (Ch = Ord('z')) Or (Ch = Ord('Z')) Then Undo Else KeyChar := False;
    Exit;
  End;
  If (Fl And KC_VIRTUALKEY) <> 0 Then
  Begin
    If Vk = VK_F1 Then Begin Command(CM_RULES); Exit; End;
    If Vk = VK_F2 Then Begin Command(CM_NEW); Exit; End;
    If (Vk = VK_SPACE) Or (Vk = VK_NEWLINE) Or (Vk = VK_ENTER) Then Begin HumanRoll; Exit; End;
    If Vk = VK_ESC Then
    Begin
      If (Sel > 0) And (Bd[IBarH] = 0) Then Sel := 0;
      CalcDest;
      Sync;
      Exit;
    End;
  End;
  If ((Fl And KC_CHAR) <> 0) And ((Fl And KC_ALT) = 0) And (Ch = 32) Then
  Begin
    HumanRoll;
    Exit;
  End;
  KeyChar := False;
End;

Function MainProc(H, Msg, Mp1, Mp2 : LongInt) : LongInt;
Var Rc : Array[0..3] Of LongInt;
Begin
  MainProc := 0;
  Case Msg Of
    WM_SIZE :
      Begin
        Dummy := WinQueryWindowRect(H, LongInt(@Rc));
        CW := Rc[2]; CH := Rc[3];
      End;
    WM_PAINT : PaintAll(H);
    WM_TIMER : If Lo16(Mp1) = 1 Then TimerTick;
    WM_BUTTON1DOWN :
      Begin
        Dummy := WinSetFocus(HWND_DESKTOP, H);
        Click(S16(Mp1), S16(Mp1 Shr 16));
        MainProc := 1;
      End;
    WM_COMMAND : Command(Lo16(Mp1));
    WM_CHAR :
      If Not KeyChar(Mp1, Mp2) Then MainProc := WinDefWindowProc(H, Msg, Mp1, Mp2) Else MainProc := 1;
    WM_CLOSE : Dummy := WinPostMsg(H, WM_QUIT, 0, 0);
  Else
    MainProc := WinDefWindowProc(H, Msg, Mp1, Mp2);
  End;
End;

{ ==================================================================== }
{ Menus                                                                 }
{ ==================================================================== }

Procedure MB(V : LongInt);
Begin
  MenuT[MenuLen] := V And 255;
  Inc(MenuLen);
End;

Procedure MW(V : LongInt);
Begin
  MB(V And 255); MB((V Shr 8) And 255);
End;

Function MenuOpen : LongInt;
Begin
  MenuOpen := MenuLen;
  MW(0); MW(0); MW(0);
End;

Procedure MenuClose(H, Count : LongInt);
Begin
  WrW(LongInt(@MenuT) + H, MenuLen - H);
  WrW(LongInt(@MenuT) + H + 4, Count);
End;

Procedure MItem(Style, Attr, Id : LongInt; S : String);
Var K : LongInt;
Begin
  MW(Style); MW(Attr); MW(Id);
  If (Style And MIS_SEPARATOR) = 0 Then
  Begin
    For K := 1 To Length(S) Do MB(Ord(S[K]));
    MB(0);
  End;
End;

{ police 8 x 16 du VGA (VIOCALLS) pour les textes agrandis }
Procedure LoadFont;
Var P, K : LongInt; Inf : Array[0..15] Of Byte;
Begin
  FontH := 0;
  For K := 0 To 15 Do Inf[K] := 0;
  WrW(LongInt(@Inf), 14); WrW(LongInt(@Inf) + 2, 1);
  If VioGetFont(LongInt(@Inf), 0) <> 0 Then Exit;
  P := RdL(LongInt(@Inf) + 8);
  K := Inf[6] Or (Inf[7] Shl 8);
  If (P = 0) Or (K < 8) Or (K > 16) Then Exit;
  FontH := K;
  For K := 0 To 256 * FontH - 1 Do Font[K] := RdB(P + K);
End;

Var
  FcF, H0, H1, H2, ScrW, ScrH, Fw, Fh, M, K, E, X, Y : LongInt;
  Dt : Array[0..15] Of Byte;
  Rc : Array[0..3] Of LongInt;
  S : String;

BEGIN
  FillChar(Dt, SizeOf(Dt), 0);
  Dummy := DosGetDateTime(LongInt(@Dt));
  Seed := Dt[0] * 3600 + Dt[1] * 60 + Dt[2] + Dt[3] * 7919;
  Msg := ''; LMsg := ''; AutoAll := 0; Level := 1; WinsH := 0; WinsC := 0; Turn := 0; Over := 0;
  Client := 0;
  For K := 1 To ParamCount Do
  Begin
    S := ParamStr(K);
    If (Length(S) > 6) And ((Copy(S, 1, 6) = '/SEED:') Or (Copy(S, 1, 6) = '/seed:')) Then
      Val(Copy(S, 7, 20), Seed, E);
    If (S = '/AUTO') Or (S = '/auto') Then AutoAll := 1;
  End;
  Hab := WinInitialize(0);
  Hmq := WinCreateMsgQueue(Hab, 64);
  LoadFont;
  Dummy := WinRegisterClass(Hab, Z('BACKGAM'), LongInt(@MainProc), 0, 0);
  FcF := FCF_TITLEBAR Or FCF_SYSMENU Or FCF_MINBUTTON Or FCF_DLGBORDER Or FCF_TASKLIST;
  Frame := WinCreateStdWindow(HWND_DESKTOP, 0, LongInt(@FcF), Z('BACKGAM'), Z2('Backgammon'), 0, 0, 0, LongInt(@Client));
  MenuLen := 0;
  H0 := MenuOpen;
  MItem(MIS_TEXT Or MIS_SUBMENU, 0, 100, '~Partie');
  H1 := MenuOpen;
  MItem(MIS_TEXT, 0, CM_NEW, '~Nouvelle partie' + Chr(9) + 'F2');
  MItem(MIS_TEXT, 0, CM_ROLL, '~Lancer les d' + Chr(130) + 's' + Chr(9) + 'Espace');
  MItem(MIS_TEXT, 0, CM_UNDO, '~Annuler le tour' + Chr(9) + 'Ctrl+Z');
  MItem(MIS_SEPARATOR, 0, 0, '');
  MItem(MIS_TEXT, 0, CM_EASY, '~Facile');
  MItem(MIS_TEXT, MIA_CHECKED, CM_NORMAL, 'N~ormal');
  MItem(MIS_SEPARATOR, 0, 0, '');
  MItem(MIS_TEXT, 0, CM_QUIT, '~Quitter');
  MenuClose(H1, 8);
  MItem(MIS_TEXT Or MIS_SUBMENU, 0, 300, 'A~ide');
  H2 := MenuOpen;
  MItem(MIS_TEXT, 0, CM_RULES, '~R' + Chr(138) + 'gles du jeu' + Chr(9) + 'F1');
  MItem(MIS_TEXT, 0, CM_ABOUT, '~A propos de Backgammon');
  MenuClose(H2, 2);
  MenuClose(H0, 2);
  M := WinCreateMenu(Frame, LongInt(@MenuT));
  Rc[0] := 0; Rc[1] := 0; Rc[2] := CWant; Rc[3] := CHWant;
  Dummy := WinCalcFrameRect(Frame, LongInt(@Rc), 0);
  Fw := Rc[2] - Rc[0]; Fh := Rc[3] - Rc[1];
  ScrW := WinQuerySysValue(HWND_DESKTOP, 20); ScrH := WinQuerySysValue(HWND_DESKTOP, 21);
  X := (ScrW - Fw) Div 2; Y := (ScrH - Fh) Div 2;
  If X < 0 Then X := 0;
  If Y < 0 Then Y := ScrH - Fh;
  Dummy := WinSetWindowPos(Frame, HWND_TOP, X, Y, Fw, Fh, SWP_SIZE Or SWP_MOVE Or SWP_ZORDER Or SWP_SHOW Or
                           SWP_ACTIVATE);
  SetMarks;
  NewGame;
  Dummy := WinStartTimer(Hab, Client, 1, 450);
  Dummy := WinSetFocus(HWND_DESKTOP, Client);
  While WinGetMsg(Hab, LongInt(@Qmsg), 0, 0, 0) <> 0 Do Dummy := WinDispatchMsg(Hab, LongInt(@Qmsg));
  Dummy := WinDestroyWindow(Frame);
END.
