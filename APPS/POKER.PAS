{ @author: Sylvain Maltais (support@gladir.com)
  @created: 2026, 2026 (Pasdows 95)
  @website(https://www.gladir.com/pasdows95)
  @abstract(Target: WPC -CW32)
  @description: POKER - poker a cinq cartes (draw) contre l'ordinateur pour
                le Presentation Manager d'OS/2-0 (dossier Jeux du bureau).
}

Program POKER;

{$APPTYPE GUI}
{$R-,S-,I-}

{ Compilation : WPC -CW32 APPS\POKER.PAS POKER.EXE   (Pasdows 95)

  Portage pour Windows 95 du jeu du Presentation Manager POKER.PAS du
  projet OS2-0 : le code du jeu est inchange ; les fonctions de PM
  qu'il appelle sont reecrites sur USER32, GDI32 et KERNEL32 (voir la
  couche PM -> Win32 plus bas).

  Portage vers OS/2-0 du prototype POKER.PAS du depot 7iles (Turbo Pascal
  et BGI) : fenetre de Presentation Manager avec menus, souris, tapis,
  cartes dessinees (comme le Solitaire - Klondike), panneau de l'argent,
  barre d'etat et apparence d'OS/2.

  Une donne : chacun mise (la mise choisie dans le menu, 50 $ comme le
  prototype) et recoit cinq cartes ; vous choisissez les cartes a echanger
  (clic ou touches 1 a 5) puis Echanger ; l'ordinateur echange les siennes.
  Ensuite : Abattre (montrer les mains), Relancer (doubler la mise :
  l'ordinateur suit ou se couche) ou Se coucher (vous perdez la mise).
  La meilleure main gagne le pot ; a combinaison egale, les hauteurs des
  cartes departagent (le prototype ne comparait que les combinaisons).
  Combinaisons : carte haute, paire, double paire, brelan, quinte (l'as
  compte aussi pour 1), couleur, full, carre, quinte flush, quinte flush
  royale. Vous commencez avec 1000 $.

  Clavier : Espace ou Entree (Distribuer, Echanger, Abattre, donne
  suivante), 1 a 5 (choisir les cartes a echanger), R (relancer), C (se
  coucher), F2 (nouvelle partie), F1 (regles).
  Parametres : /SEED:n (donnes reproductibles, pour les essais). }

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
  VK_NEWLINE = $08; VK_SPACE = $10; VK_ENTER = $1E; VK_F1 = $20; VK_F2 = $21;
  CLR_WHITE = -2; CLR_BLACK = -1; CLR_BLUE = 1; CLR_RED = 2; CLR_PINK = 3; CLR_GREEN = 4; CLR_CYAN = 5;
  CLR_YELLOW = 6; CLR_DARKGRAY = 8; CLR_DARKBLUE = 9; CLR_DARKRED = 10; CLR_DARKGREEN = 12;
  CLR_DARKCYAN = 13; CLR_BROWN = 14; CLR_PALEGRAY = 15;
  DRO_FILL = 1; DRO_OUTLINE = 2;
  CM_NEW = 101; CM_ACT = 102; CM_RAISE = 103; CM_FOLD = 104; CM_QUIT = 105;
  CM_BET10 = 111; CM_BET25 = 112; CM_BET50 = 113; CM_BET100 = 114;
  CM_RULES = 301; CM_HANDS = 302; CM_ABOUT = 303;
  { combinaisons }
  HIGH_CARD = 0; ONE_PAIR = 1; TWO_PAIR = 2; THREE_KIND = 3; STRAIGHT = 4; C_FLUSH = 5; FULL_HOUSE = 6;
  FOUR_KIND = 7; STRAIGHT_FLUSH = 8; ROYAL_FLUSH = 9;
  { disposition (zone client, Y vers le bas) }
  CardW = 70; CardH = 96;
  TX = 8; TY = 8; TW = 440; THt = 382;   { tapis }
  HX = 26; HStep = 84;                    { premiere carte, pas }
  CpuY = 36; PlyY = 258;                  { haut des cartes }
  PnX = 460; PW = 140;
  CWant = 608; CHWant = 420;
  StartMoney = 1000;

Type
  THand = Array[0..4] Of LongInt;

Var
  Hab, Hmq, Frame, Client, Dummy, CW, CH, Hps : LongInt;
  Deck : Array[0..51] Of LongInt;
  NDeck : LongInt;
  PH, CHd : THand;                       { mains : vous, l'ordinateur }
  PSel : THand;                          { cartes a echanger }
  Phase, Money, Bet, HandBet, Pot, Seed, CpuSwap, Result, Hands, Won, Folded, Raised : LongInt;
  PName, CName, Msg, LMsg : String;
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

Function Dollars(V : LongInt) : String;
Begin
  Dollars := IStr(V) + ' $';
End;

Function MinI(A, B : LongInt) : LongInt;
Begin
  If A < B Then MinI := A Else MinI := B;
End;

Function MaxI(A, B : LongInt) : LongInt;
Begin
  If A > B Then MaxI := A Else MaxI := B;
End;

{ --- dessin --- }
Procedure GBox(Hps, X1, Y1, X2, Y2, C, Fl, R : LongInt);
Var P : Array[0..1] Of LongInt;
Begin
  Dummy := GpiSetColor(Hps, C);
  P[0] := X1; P[1] := Y1;
  Dummy := GpiMove(Hps, LongInt(@P));
  P[0] := X2; P[1] := Y2;
  Dummy := GpiBox(Hps, Fl, LongInt(@P), R, R);
End;

Procedure GLn(Hps, X1, Y1, X2, Y2, C : LongInt);
Var P : Array[0..1] Of LongInt;
Begin
  Dummy := GpiSetColor(Hps, C);
  P[0] := X1; P[1] := Y1;
  Dummy := GpiMove(Hps, LongInt(@P));
  P[0] := X2; P[1] := Y2;
  Dummy := GpiLine(Hps, LongInt(@P));
End;

{ texte : coin bas gauche (X, Y) }
Procedure TextXY(Hps, X, Y : LongInt; S : String; Fg, Bg : LongInt);
Var Rc : Array[0..3] Of LongInt;
Begin
  If S = '' Then Exit;
  PutZ(LongInt(@TxtBuf), S);
  Rc[0] := X; Rc[1] := Y; Rc[2] := X + Length(S) * 8; Rc[3] := Y + 16;
  Dummy := WinDrawText(Hps, Length(S), LongInt(@TxtBuf), LongInt(@Rc), Fg, Bg, 0);
End;

{ --- barre de menus : modele de PM (cb, version, nombre, articles) --- }
{ ==================================================================== }
{ Cartes                                                                }
{ ==================================================================== }
{ carte : couleur * 13 + rang (0 as ... 12 roi) ; couleurs : 0 coeur,
  1 carreau, 2 trefle, 3 pique }

Function Rank(C : LongInt) : LongInt;
Begin
  Rank := C Mod 13;
End;

Function Suit(C : LongInt) : LongInt;
Begin
  Suit := C Div 13;
End;

Function IsRed(C : LongInt) : Boolean;
Begin
  IsRed := Suit(C) < 2;
End;

Function RankName(R : LongInt) : String;
Begin
  Case R Of
    0 : RankName := 'A';
    10 : RankName := 'V';
    11 : RankName := 'D';
    12 : RankName := 'R';
  Else
    RankName := IStr(R + 1);
  End;
End;

{ symbole de la couleur (police : 3 coeur, 4 carreau, 5 trefle, 6 pique) }
Function SuitCh(C : LongInt) : String;
Begin
  SuitCh := Chr(3 + Suit(C));
End;

Procedure DrawBack(Hps, X, Y : LongInt);
Var K : LongInt;
Begin
  GBox(Hps, X, Y, X + CardW - 1, Y + CardH - 1, CLR_WHITE, DRO_FILL, 10);
  GBox(Hps, X, Y, X + CardW - 1, Y + CardH - 1, CLR_BLACK, DRO_OUTLINE, 10);
  GBox(Hps, X + 4, Y + 4, X + CardW - 5, Y + CardH - 5, CLR_DARKBLUE, DRO_FILL, 6);
  { treillis original : losanges bleus }
  K := 0;
  While K < CardW + CardH Do
  Begin
    GLn(Hps, X + 5 + MaxI(0, K - CardH + 10), Y + 5 + MinI(K, CardH - 10), X + 5 + MinI(K, CardW - 10),
        Y + 5 + MaxI(0, K - CardW + 10), CLR_BLUE);
    K := K + 8;
  End;
  GBox(Hps, X + CardW Div 2 - 14, Y + CardH Div 2 - 12, X + CardW Div 2 + 14, Y + CardH Div 2 + 12, CLR_YELLOW,
       DRO_FILL, 24);
  TextXY(Hps, X + CardW Div 2 - 8, Y + CardH Div 2 - 8, '2', CLR_DARKBLUE, CLR_YELLOW);
End;

{ disposition des symboles d'une carte numerotee : colonne (G, C, D) et
  ligne (0 a 6) de chaque symbole }
Function PipLayout(N : LongInt) : String;
Begin
  Case N Of
    1 : PipLayout := 'C3';
    2 : PipLayout := 'C0C6';
    3 : PipLayout := 'C0C3C6';
    4 : PipLayout := 'G0D0G6D6';
    5 : PipLayout := 'G0D0C3G6D6';
    6 : PipLayout := 'G0D0G3D3G6D6';
    7 : PipLayout := 'G0D0C1G3D3G6D6';
    8 : PipLayout := 'G0D0C1G3D3C5G6D6';
    9 : PipLayout := 'G0D0G2D2C3G4D4G6D6';
  Else
    PipLayout := 'G0D0C1G2D2G4D4C5G6D6';
  End;
End;

Procedure DrawPips(Hps, X, Y, C : LongInt; Fg : LongInt);
Var L, S : String; K, Px, Py, Cx : LongInt;
Begin
  L := PipLayout(Rank(C) + 1);
  S := SuitCh(C);
  Cx := X + CardW Div 2 - 4;
  K := 1;
  While K < Length(L) Do
  Begin
    Case L[K] Of
      'G' : Px := Cx - 14;
      'D' : Px := Cx + 14;
    Else
      Px := Cx;
    End;
    Py := Y + CardH - 34 - ((Ord(L[K + 1]) - 48) * (CardH - 50)) Div 6;
    TextXY(Hps, Px, Py, S, Fg, CLR_WHITE);
    K := K + 2;
  End;
End;

Procedure DrawFace(Hps, X, Y, C : LongInt; Hilite : Boolean);
Var Fg, Bg : LongInt; S : String;
Begin
  If Hilite Then Bg := CLR_YELLOW Else Bg := CLR_WHITE;
  GBox(Hps, X, Y, X + CardW - 1, Y + CardH - 1, Bg, DRO_FILL, 10);
  GBox(Hps, X, Y, X + CardW - 1, Y + CardH - 1, CLR_BLACK, DRO_OUTLINE, 10);
  If IsRed(C) Then Fg := CLR_RED Else Fg := CLR_BLACK;
  S := RankName(Rank(C));
  TextXY(Hps, X + 4, Y + CardH - 20, S, Fg, Bg);
  TextXY(Hps, X + 4 + Length(S) * 8, Y + CardH - 20, SuitCh(C), Fg, Bg);
  If Rank(C) >= 10 Then
  Begin
    { figure : cadre colore, lettre et symbole }
    GBox(Hps, X + 16, Y + 22, X + CardW - 17, Y + CardH - 23, CLR_DARKBLUE, DRO_OUTLINE, 0);
    GBox(Hps, X + 17, Y + 23, X + CardW - 18, Y + CardH - 24, CLR_YELLOW, DRO_FILL, 0);
    GBox(Hps, X + 22, Y + CardH Div 2 - 2, X + CardW - 23, Y + CardH - 30, Fg, DRO_FILL, 8);
    TextXY(Hps, X + CardW Div 2 - 8, Y + CardH Div 2 - 18, S + SuitCh(C), Fg, CLR_YELLOW);
    GLn(Hps, X + 22, Y + CardH Div 2 - 2, X + CardW Div 2, Y + CardH - 30, CLR_YELLOW);
    GLn(Hps, X + CardW Div 2, Y + CardH - 30, X + CardW - 23, Y + CardH Div 2 - 2, CLR_YELLOW);
  End
  Else If Rank(C) = 0 Then
  Begin
    GBox(Hps, X + CardW Div 2 - 14, Y + CardH Div 2 - 14, X + CardW Div 2 + 14, Y + CardH Div 2 + 14, Fg,
         DRO_OUTLINE, 28);
    TextXY(Hps, X + CardW Div 2 - 4, Y + CardH Div 2 - 8, SuitCh(C), Fg, Bg);
  End
  Else DrawPips(Hps, X, Y, C, Fg);
  { indice du coin bas droit apres les symboles (leur fond ne le cache pas) }
  TextXY(Hps, X + CardW - 6 - (Length(S) + 1) * 8, Y + 4, S + SuitCh(C), Fg, Bg);
End;

{ valeur d'une carte pour le poker : 2 .. 14 (l'as est haut) }
Function CVal(C : LongInt) : LongInt;
Begin
  If Rank(C) = 0 Then CVal := 14 Else CVal := Rank(C) + 1;
End;

Var
  GV, GN : Array[0..4] Of LongInt;      { groupes de la derniere main analysee }
  NGroups, HType, HHigh : LongInt;

{ analyse : combinaison (HType), groupes (valeur, nombre) tries par nombre
  puis par valeur ; HHigh = carte haute d'une quinte }
Procedure Analyse(Var H : THand);
Var Cnt : Array[2..14] Of LongInt; I, J, V, N, T : LongInt; Fl, St : Boolean;
Begin
  For V := 2 To 14 Do Cnt[V] := 0;
  For I := 0 To 4 Do Inc(Cnt[CVal(H[I])]);
  NGroups := 0;
  For N := 4 DownTo 1 Do
    For V := 14 DownTo 2 Do
      If Cnt[V] = N Then
      Begin
        GV[NGroups] := V; GN[NGroups] := N;
        Inc(NGroups);
      End;
  Fl := True;
  For I := 1 To 4 Do If Suit(H[I]) <> Suit(H[0]) Then Fl := False;
  St := False; HHigh := 0;
  If NGroups = 5 Then
  Begin
    If GV[0] - GV[4] = 4 Then
    Begin
      St := True; HHigh := GV[0];
    End
    Else If (GV[0] = 14) And (GV[1] = 5) Then
    Begin
      { quinte blanche : A 2 3 4 5 (l'as compte pour 1) }
      St := True; HHigh := 5;
      For J := 0 To 3 Do GV[J] := GV[J + 1];
      GV[4] := 1;
    End;
  End;
  If St And Fl Then
  Begin
    If HHigh = 14 Then T := ROYAL_FLUSH Else T := STRAIGHT_FLUSH;
  End
  Else If GN[0] = 4 Then T := FOUR_KIND
  Else If (GN[0] = 3) And (GN[1] = 2) Then T := FULL_HOUSE
  Else If Fl Then T := C_FLUSH
  Else If St Then T := STRAIGHT
  Else If GN[0] = 3 Then T := THREE_KIND
  Else If (GN[0] = 2) And (GN[1] = 2) Then T := TWO_PAIR
  Else If GN[0] = 2 Then T := ONE_PAIR
  Else T := HIGH_CARD;
  HType := T;
End;

{ force de la main : combinaison puis hauteurs (pour departager) }
Function HandScore(Var H : THand) : LongInt;
Var S, I : LongInt;
Begin
  Analyse(H);
  S := HType;
  For I := 0 To 4 Do
    If I < NGroups Then S := S * 15 + GV[I] Else S := S * 15;
  HandScore := S;
End;

Function ValName(V : LongInt; Plural : Boolean) : String;
Begin
  Case V Of
    1, 14 : ValName := 'as';
    13 : If Plural Then ValName := 'rois' Else ValName := 'roi';
    12 : If Plural Then ValName := 'dames' Else ValName := 'dame';
    11 : If Plural Then ValName := 'valets' Else ValName := 'valet';
  Else
    ValName := IStr(V);
  End;
End;

{ << de rois >>, << d'as >> }
Function DeVal(V : LongInt) : String;
Begin
  If (V = 14) Or (V = 1) Then DeVal := 'd''as' Else DeVal := 'de ' + ValName(V, True);
End;

Function AuVal(V : LongInt) : String;
Begin
  If V = 14 Then AuVal := Chr(133) + ' l''as'
  Else If V >= 11 Then
  Begin
    If V = 12 Then AuVal := Chr(133) + ' la dame' Else AuVal := 'au ' + ValName(V, False);
  End
  Else AuVal := 'au ' + IStr(V);
End;

Function HandName(Var H : THand) : String;
Begin
  Analyse(H);
  Case HType Of
    HIGH_CARD : HandName := 'Hauteur ' + ValName(GV[0], False);
    ONE_PAIR : HandName := 'Paire ' + DeVal(GV[0]);
    TWO_PAIR : HandName := 'Double paire (' + ValName(GV[0], True) + ' et ' + ValName(GV[1], True) + ')';
    THREE_KIND : HandName := 'Brelan ' + DeVal(GV[0]);
    STRAIGHT : HandName := 'Quinte ' + AuVal(HHigh);
    C_FLUSH : HandName := 'Couleur ' + AuVal(GV[0]);
    FULL_HOUSE : HandName := 'Full aux ' + ValName(GV[0], True) + ' par les ' + ValName(GV[1], True);
    FOUR_KIND : HandName := 'Carr' + Chr(130) + ' ' + DeVal(GV[0]);
    STRAIGHT_FLUSH : HandName := 'Quinte flush ' + AuVal(HHigh);
  Else
    HandName := 'Quinte flush royale';
  End;
End;

{ ==================================================================== }
{ Donne                                                                 }
{ ==================================================================== }

Procedure Shuffle;
Var I, J, T : LongInt;
Begin
  For I := 0 To 51 Do Deck[I] := I;
  For I := 51 DownTo 1 Do
  Begin
    J := Rnd(I + 1);
    T := Deck[I]; Deck[I] := Deck[J]; Deck[J] := T;
  End;
  NDeck := 52;
End;

Function DrawCard : LongInt;
Begin
  Dec(NDeck);
  DrawCard := Deck[NDeck];
End;

{ cartes que l'ordinateur garde (Keep[i] = 1) }
Procedure CpuChoose(Var H : THand; Var Keep : THand);
Var I, J, N, S, V, Lo, Hi, Best : LongInt; Cnt : Array[0..3] Of LongInt;
Begin
  For I := 0 To 4 Do Keep[I] := 0;
  Analyse(H);
  If HType >= STRAIGHT Then
  Begin
    For I := 0 To 4 Do Keep[I] := 1;
    Exit;
  End;
  If HType >= ONE_PAIR Then
  Begin
    { garde les paires, brelans et carres }
    For I := 0 To 4 Do
      For J := 0 To NGroups - 1 Do
        If (GN[J] >= 2) And (CVal(H[I]) = GV[J]) Then Keep[I] := 1;
    Exit;
  End;
  { quatre cartes de la meme couleur : on tire a la couleur }
  For S := 0 To 3 Do Cnt[S] := 0;
  For I := 0 To 4 Do Inc(Cnt[Suit(H[I])]);
  For S := 0 To 3 Do
    If Cnt[S] = 4 Then
    Begin
      For I := 0 To 4 Do If Suit(H[I]) = S Then Keep[I] := 1;
      Exit;
    End;
  { quatre cartes qui se suivent (quinte ouverte) }
  For J := 0 To 4 Do
  Begin
    Lo := 15; Hi := 0;
    For I := 0 To 4 Do
      If I <> J Then
      Begin
        V := CVal(H[I]);
        If V < Lo Then Lo := V;
        If V > Hi Then Hi := V;
      End;
    If (Hi - Lo = 3) And (Hi < 14) Then
    Begin
      For I := 0 To 4 Do If I <> J Then Keep[I] := 1;
      Exit;
    End;
  End;
  { sinon : la plus haute carte si c'est une figure ou un as }
  Best := 0;
  For I := 1 To 4 Do If CVal(H[I]) > CVal(H[Best]) Then Best := I;
  If CVal(H[Best]) >= 11 Then Keep[Best] := 1;
  N := 0;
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
{ Dessin                                                                }
{ ==================================================================== }

{ carte dont le coin haut gauche est (X, Y) (Y vers le bas) }
Procedure CardAt(X, Y, C : LongInt; Face, Hilite : Boolean);
Var Yb : LongInt;
Begin
  Yb := CH - Y - CardH;
  If Face Then DrawFace(Hps, X, Yb, C, Hilite) Else DrawBack(Hps, X, Yb);
End;

Procedure Button(X, Y, W, H : LongInt; S : String; On : Boolean);
Begin
  FBar(X, Y, X + W - 1, Y + H - 1, CLR_PALEGRAY);
  Edge(X, Y, X + W - 1, Y + H - 1, CLR_WHITE, CLR_BLACK);
  Edge(X + 1, Y + 1, X + W - 2, Y + H - 2, CLR_PALEGRAY, CLR_DARKGRAY);
  If On Then OutTxt(X + (W - Length(S) * 8) Div 2, Y + (H - 16) Div 2, S, CLR_BLACK, CLR_PALEGRAY)
  Else OutTxt(X + (W - Length(S) * 8) Div 2, Y + (H - 16) Div 2, S, CLR_DARKGRAY, CLR_PALEGRAY);
End;

Function Label1 : String;
Begin
  Case Phase Of
    0 : Label1 := 'Distribuer';
    1 : Label1 := Chr(144) + 'changer';
    2 : Label1 := 'Abattre';
  Else
    Label1 := 'Donne suivante';
  End;
End;

Procedure CenterTxt(Y : LongInt; S : String; Fg : LongInt);
Begin
  OutTxt(TX + (TW - Length(S) * 8) Div 2, Y, S, Fg, CLR_DARKGREEN);
End;

Procedure DrawTable;
Var I, X, Y : LongInt; S : String;
Begin
  FBar(TX, TY, TX + TW - 1, TY + THt - 1, CLR_DARKGREEN);
  Edge(TX - 2, TY - 2, TX + TW + 1, TY + THt + 1, CLR_DARKGRAY, CLR_WHITE);
  Edge(TX - 1, TY - 1, TX + TW, TY + THt, CLR_BLACK, CLR_PALEGRAY);
  S := 'Ordinateur';
  If (Phase >= 2) And (Folded <> 2) Then
  Begin
    If CpuSwap = 0 Then S := S + ' (servi)'
    Else S := S + ' (' + IStr(CpuSwap) + ' carte(s) ' + Chr(130) + 'chang' + Chr(130) + 'e(s))';
  End;
  If Folded = 2 Then S := S + ' : se couche';
  OutTxt(TX + HX, TY + 6, S, CLR_WHITE, CLR_DARKGREEN);
  If Phase = 0 Then
  Begin
    CenterTxt(TY + 170, 'Mise : ' + Dollars(Bet) + ' par donne', CLR_WHITE);
    CenterTxt(TY + 194, 'Cliquez Distribuer (ou Espace).', CLR_YELLOW);
    Exit;
  End;
  For I := 0 To 4 Do
    CardAt(TX + HX + I * HStep, CpuY, CHd[I], (Phase = 3) And (Folded = 0), False);
  If (Phase = 3) And (Folded = 0) Then CenterTxt(CpuY + CardH + 6, CName, CLR_YELLOW);
  CenterTxt(TY + 156, 'Pot : ' + Dollars(Pot), CLR_WHITE);
  If Phase = 3 Then
  Begin
    If Result = 1 Then S := 'GAGN' + Chr(144) + ' !' Else If Result = 2 Then S := 'PERDU'
    Else S := Chr(144) + 'GALIT' + Chr(144);
    If Result = 1 Then BigText(TX + (TW - Length(S) * 16) Div 2, TY + 178, S, CLR_YELLOW, CLR_DARKGREEN)
    Else BigText(TX + (TW - Length(S) * 16) Div 2, TY + 178, S, CLR_WHITE, CLR_DARKGREEN);
  End;
  CenterTxt(PlyY - 30, 'Vous : ' + PName, CLR_YELLOW);
  For I := 0 To 4 Do
  Begin
    X := TX + HX + I * HStep; Y := PlyY;
    If PSel[I] <> 0 Then
    Begin
      Y := PlyY - 12;
      OutTxt(X + (CardW - 56) Div 2, PlyY + CardH + 4, Chr(144) + 'CHANGE', CLR_YELLOW, CLR_DARKGREEN);
    End;
    CardAt(X, Y, PH[I], (Folded <> 1) Or True, PSel[I] <> 0);
    If Phase = 1 Then OutTxt(X + CardW Div 2 - 4, PlyY + CardH + 20, IStr(I + 1), CLR_PALEGRAY, CLR_DARKGREEN);
  End;
End;

Procedure DrawPanel;
Var S : String;
Begin
  BigText(PnX + (PW - 5 * 16) Div 2, TY + 2, 'POKER', CLR_DARKBLUE, CLR_PALEGRAY);
  OutTxt(PnX, TY + 44, 'Votre argent', CLR_BLACK, CLR_PALEGRAY);
  Edge(PnX, TY + 62, PnX + PW - 1, TY + 102, CLR_DARKGRAY, CLR_WHITE);
  Edge(PnX + 1, TY + 63, PnX + PW - 2, TY + 101, CLR_BLACK, CLR_PALEGRAY);
  FBar(PnX + 2, TY + 64, PnX + PW - 3, TY + 100, CLR_WHITE);
  S := Dollars(Money);
  BigText(PnX + PW - 8 - Length(S) * 16, TY + 66, S, CLR_DARKGREEN, CLR_WHITE);
  OutTxt(PnX, TY + 112, 'Mise : ' + Dollars(Bet), CLR_BLACK, CLR_PALEGRAY);
  OutTxt(PnX, TY + 130, 'Donnes : ' + IStr(Hands), CLR_BLACK, CLR_PALEGRAY);
  OutTxt(PnX, TY + 148, 'Gagn' + Chr(130) + 'es : ' + IStr(Won), CLR_BLACK, CLR_PALEGRAY);
  Button(PnX, TY + 214, PW, 30, Label1, True);
  Button(PnX, TY + 250, PW, 30, 'Relancer', Phase = 2);
  Button(PnX, TY + 286, PW, 30, 'Se coucher', Phase = 2);
  Button(PnX, TY + 340, PW, 30, 'Nouvelle partie', True);
End;

Procedure DrawStatus;
Begin
  FBar(0, CH - 22, CW - 1, CH - 1, CLR_PALEGRAY);
  Edge(2, CH - 21, CW - 3, CH - 2, CLR_DARKGRAY, CLR_WHITE);
  OutTxt(8, CH - 19, Msg, CLR_BLACK, CLR_PALEGRAY);
End;

Procedure PaintAll(H : LongInt);
Begin
  Hps := WinBeginPaint(H, 0, 0);
  FBar(0, 0, CW - 1, CH - 1, CLR_PALEGRAY);
  DrawTable;
  DrawPanel;
  DrawStatus;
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
  SetMark(CM_BET10, Bet = 10); SetMark(CM_BET25, Bet = 25);
  SetMark(CM_BET50, Bet = 50); SetMark(CM_BET100, Bet = 100);
End;

Procedure NewGame;
Var I : LongInt;
Begin
  Money := StartMoney; Hands := 0; Won := 0; Phase := 0; Pot := 0; Folded := 0;
  For I := 0 To 4 Do PSel[I] := 0;
  Msg := 'Nouvelle partie : vous avez ' + Dollars(Money) + '. Cliquez Distribuer (Espace).';
  Redraw;
End;

Procedure Deal;
Var I : LongInt;
Begin
  If Money < Bet Then
  Begin
    If Ask('Vous n''avez plus assez d''argent pour miser ' + Dollars(Bet) + '.' + Chr(10) + Chr(10) +
           'Une nouvelle partie (' + Dollars(StartMoney) + ') ?', 'Poker', MB_YESNO Or MB_QUERY) = MBID_YES Then
      NewGame;
    Exit;
  End;
  HandBet := Bet;
  Money := Money - HandBet;
  Pot := 2 * HandBet;
  Shuffle;
  For I := 0 To 4 Do
  Begin
    PH[I] := DrawCard;
    CHd[I] := DrawCard;
    PSel[I] := 0;
  End;
  PName := HandName(PH);
  Phase := 1; Folded := 0; Raised := 0; CpuSwap := 0; Result := 0;
  Msg := 'Choisissez les cartes ' + Chr(133) + ' ' + Chr(130) + 'changer (clic ou 1 ' + Chr(133) +
         ' 5), puis ' + Chr(144) + 'changer.';
  Redraw;
End;

Procedure Exchange;
Var I, N : LongInt; Keep : THand;
Begin
  N := 0;
  For I := 0 To 4 Do
    If PSel[I] <> 0 Then
    Begin
      PH[I] := DrawCard;
      PSel[I] := 0;
      Inc(N);
    End;
  CpuChoose(CHd, Keep);
  CpuSwap := 0;
  For I := 0 To 4 Do
    If Keep[I] = 0 Then
    Begin
      CHd[I] := DrawCard;
      Inc(CpuSwap);
    End;
  PName := HandName(PH);
  Phase := 2;
  If N = 0 Then Msg := 'Vous ' + Chr(136) + 'tes servi. ' Else Msg := IStr(N) + ' carte(s) ' + Chr(130) + 'chang' +
    Chr(130) + 'e(s). ';
  Msg := Msg + 'Abattre, Relancer (+' + Dollars(HandBet) + ') ou Se coucher ?';
  Redraw;
End;

Procedure Showdown;
Var Ps, Cs : LongInt;
Begin
  Ps := HandScore(PH); Cs := HandScore(CHd);
  PName := HandName(PH); CName := HandName(CHd);
  Inc(Hands);
  If Ps > Cs Then
  Begin
    Result := 1; Money := Money + Pot; Inc(Won);
    Msg := 'Vous gagnez ' + Dollars(Pot) + ' : ' + PName + ' contre ' + CName + '.';
  End
  Else If Cs > Ps Then
  Begin
    Result := 2;
    Msg := 'L''ordinateur gagne le pot avec : ' + CName + '.';
  End
  Else
  Begin
    Result := 0; Money := Money + Pot Div 2;
    Msg := Chr(144) + 'galit' + Chr(130) + ' : le pot est partag' + Chr(130) + '.';
  End;
  Phase := 3;
  Redraw;
End;

Procedure DoRaise;
Var Call : Boolean;
Begin
  If Phase <> 2 Then Exit;
  If Money < HandBet Then
  Begin
    Dummy := WinAlarm(HWND_DESKTOP, 0);
    Msg := 'Pas assez d''argent pour relancer.';
    Redraw;
    Exit;
  End;
  Money := Money - HandBet;
  Raised := 1;
  { l'ordinateur suit avec une double paire ou mieux, une paire de 9 ou
    mieux, ou parfois pour voir }
  Analyse(CHd);
  Call := (HType >= TWO_PAIR) Or ((HType = ONE_PAIR) And (GV[0] >= 9)) Or (Rnd(4) = 0);
  If Call Then
  Begin
    Pot := Pot + 2 * HandBet;
    Showdown;
    Msg := 'L''ordinateur suit. ' + Msg;
    Redraw;
  End
  Else
  Begin
    Folded := 2; Result := 1; Inc(Hands); Inc(Won);
    Money := Money + Pot + HandBet;
    Msg := 'L''ordinateur se couche : vous gagnez le pot (' + Dollars(Pot) + ').';
    Phase := 3;
    Redraw;
  End;
End;

Procedure Fold;
Begin
  If Phase <> 2 Then Exit;
  Folded := 1; Result := 2; Inc(Hands);
  Msg := 'Vous vous couchez : l''ordinateur ramasse le pot (' + Dollars(Pot) + ').';
  Phase := 3;
  Redraw;
End;

Procedure MainAction;
Begin
  Case Phase Of
    1 : Exchange;
    2 : Showdown;
  Else
    Deal;
  End;
End;

Procedure ToggleCard(I : LongInt);
Begin
  If Phase <> 1 Then
  Begin
    Dummy := WinAlarm(HWND_DESKTOP, 0);
    Exit;
  End;
  PSel[I] := 1 - PSel[I];
  Redraw;
End;

Procedure SetBet(B : LongInt);
Begin
  Bet := B;
  SetMarks;
  If (Phase = 1) Or (Phase = 2) Then Msg := 'La nouvelle mise (' + Dollars(B) + ') vaudra pour la prochaine donne.';
  Redraw;
End;

Procedure Command(Id : LongInt);
Begin
  Case Id Of
    CM_NEW : NewGame;
    CM_ACT : MainAction;
    CM_RAISE : DoRaise;
    CM_FOLD : Fold;
    CM_BET10 : SetBet(10);
    CM_BET25 : SetBet(25);
    CM_BET50 : SetBet(50);
    CM_BET100 : SetBet(100);
    CM_QUIT : Dummy := WinPostMsg(Client, WM_CLOSE, 0, 0);
    CM_RULES : Begin
      LClr;
      LAdd('' + 'Poker ' + Chr(133) + ' cinq cartes contre l''ordinateur. Chacun mise et re' + Chr(135) +
           'oit cinq cartes. Choisissez les cartes ' + Chr(133) + ' ' + Chr(130) + 'changer ' +
           '(clic ou touches 1 ' + Chr(133) + ' 5) puis ' + Chr(144) + 'changer ; l''ordinateur ' + Chr(130));
      LAdd('' + 'change les siennes. Ensuite : Abattre (comparer les mains), Relancer ' +
           '(doubler la mise ; l''ordinateur suit ou se couche) ou Se coucher (perdre la mise). ' +
           'La meilleure main ramasse le pot ; ' + Chr(133));
      LAdd('' + ' combinaison ' + Chr(130) + 'gale, ' + 'les hauteurs des cartes d' + Chr(130) + 'partagent.' +
           Chr(10) + Chr(10) + 'Clavier : Espace ou Entr' + Chr(130) +
           'e (action principale), R (relancer), C (se ' + 'coucher), F2 (nouvelle partie).');
      Dummy := LMsgBox('Poker - R' + Chr(138) + 'gles', MB_OK Or MB_INFORMATION);
    End;
    CM_HANDS : Begin
      LClr;
      LAdd('' + 'Du plus faible au plus fort :' + Chr(10) + 'Carte haute' + Chr(10) + 'Paire (deux cartes de m' +
           Chr(136) + 'me valeur)' + Chr(10) + 'Double paire' + Chr(10) + 'Brelan (trois cartes de m' + Chr(136) +
           'me valeur)' + Chr(10) + 'Quinte (cinq cartes qui se suivent ; l''as compte aussi pour 1)' + Chr(10));
      LAdd('' + 'Couleur (cinq cartes de la m' + Chr(136) + 'me couleur)' + Chr(10) +
           'Full (un brelan et une paire)' + Chr(10) + 'Carr' + Chr(130) + ' (quatre cartes de ' + 'm' +
           Chr(136) + 'me valeur)' + Chr(10) + 'Quinte flush (quinte dans une couleur)' + Chr(10) +
           'Quinte flush royale (du 10 ' + Chr(133) + ' l''as)');
      Dummy := LMsgBox('Poker - Combinaisons', MB_OK Or MB_INFORMATION);
    End;
    CM_ABOUT : Dummy := Ask('Poker pour OS/2-0 (Presentation Manager), port' + Chr(130) + ' du prototype ' +
                            'POKER.PAS de 7iles.' + Chr(10) + 'Programme ' + Chr(130) + 'crit en Pascal et ' +
                            'compil' + Chr(130) + ' par OS2PC.', 'A propos du Poker', MB_OK Or MB_INFORMATION);
  End;
End;

{ ==================================================================== }
{ Souris et clavier                                                     }
{ ==================================================================== }

Procedure Click(Mx, My : LongInt);
Var X, Y, I, Cx : LongInt;
Begin
  X := Mx; Y := CH - 1 - My;
  If (Y >= PlyY - 12) And (Y < PlyY + CardH) Then
    For I := 0 To 4 Do
    Begin
      Cx := TX + HX + I * HStep;
      If (X >= Cx) And (X < Cx + CardW) Then
      Begin
        ToggleCard(I);
        Exit;
      End;
    End;
  If (X >= PnX) And (X < PnX + PW) Then
  Begin
    If (Y >= TY + 214) And (Y < TY + 244) Then MainAction
    Else If (Y >= TY + 250) And (Y < TY + 280) Then DoRaise
    Else If (Y >= TY + 286) And (Y < TY + 316) Then Fold
    Else If (Y >= TY + 340) And (Y < TY + 370) Then NewGame;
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
  If (Fl And KC_VIRTUALKEY) <> 0 Then
  Begin
    If Vk = VK_F1 Then Begin Command(CM_RULES); Exit; End;
    If Vk = VK_F2 Then Begin Command(CM_NEW); Exit; End;
    If (Vk = VK_SPACE) Or (Vk = VK_NEWLINE) Or (Vk = VK_ENTER) Then Begin MainAction; Exit; End;
  End;
  If ((Fl And KC_CHAR) = 0) Or ((Fl And (KC_ALT Or KC_CTRL)) <> 0) Then
  Begin
    KeyChar := False;
    Exit;
  End;
  If (Ch >= 49) And (Ch <= 53) Then ToggleCard(Ch - 49)
  Else If Ch = 32 Then MainAction
  Else If (Ch = 82) Or (Ch = 114) Then DoRaise
  Else If (Ch = 67) Or (Ch = 99) Then Fold
  Else If (Ch = 78) Or (Ch = 110) Then MainAction
  Else KeyChar := False;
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
  Fl, H0, H1, H2, Sw, Sh, Fw, Fh, M, K, E, X, Y : LongInt;
  Dt : Array[0..15] Of Byte;
  Rc : Array[0..3] Of LongInt;
  S : String;

BEGIN
  FillChar(Dt, SizeOf(Dt), 0);
  Dummy := DosGetDateTime(LongInt(@Dt));
  Seed := Dt[0] * 3600 + Dt[1] * 60 + Dt[2] + Dt[3] * 7919;
  Msg := ''; LMsg := ''; Bet := 50; Phase := 0;
  Client := 0;
  For K := 1 To ParamCount Do
  Begin
    S := ParamStr(K);
    If (Length(S) > 6) And ((Copy(S, 1, 6) = '/SEED:') Or (Copy(S, 1, 6) = '/seed:')) Then
      Val(Copy(S, 7, 20), Seed, E);
  End;
  Hab := WinInitialize(0);
  Hmq := WinCreateMsgQueue(Hab, 64);
  LoadFont;
  Dummy := WinRegisterClass(Hab, Z('POKER'), LongInt(@MainProc), 0, 0);
  Fl := FCF_TITLEBAR Or FCF_SYSMENU Or FCF_MINBUTTON Or FCF_DLGBORDER Or FCF_TASKLIST;
  Frame := WinCreateStdWindow(HWND_DESKTOP, 0, LongInt(@Fl), Z('POKER'), Z2('Poker'), 0, 0, 0, LongInt(@Client));
  MenuLen := 0;
  H0 := MenuOpen;
  MItem(MIS_TEXT Or MIS_SUBMENU, 0, 100, '~Partie');
  H1 := MenuOpen;
  MItem(MIS_TEXT, 0, CM_NEW, '~Nouvelle partie' + Chr(9) + 'F2');
  MItem(MIS_TEXT, 0, CM_ACT, '~Distribuer / action' + Chr(9) + 'Espace');
  MItem(MIS_TEXT, 0, CM_RAISE, '~Relancer' + Chr(9) + 'R');
  MItem(MIS_TEXT, 0, CM_FOLD, 'Se ~coucher' + Chr(9) + 'C');
  MItem(MIS_SEPARATOR, 0, 0, '');
  MItem(MIS_TEXT, 0, CM_BET10, 'Mise de 10 $');
  MItem(MIS_TEXT, 0, CM_BET25, 'Mise de 25 $');
  MItem(MIS_TEXT, MIA_CHECKED, CM_BET50, 'Mise de 50 $');
  MItem(MIS_TEXT, 0, CM_BET100, 'Mise de 100 $');
  MItem(MIS_SEPARATOR, 0, 0, '');
  MItem(MIS_TEXT, 0, CM_QUIT, '~Quitter');
  MenuClose(H1, 11);
  MItem(MIS_TEXT Or MIS_SUBMENU, 0, 300, 'A~ide');
  H2 := MenuOpen;
  MItem(MIS_TEXT, 0, CM_RULES, '~R' + Chr(138) + 'gles du jeu' + Chr(9) + 'F1');
  MItem(MIS_TEXT, 0, CM_HANDS, '~Combinaisons');
  MItem(MIS_TEXT, 0, CM_ABOUT, '~A propos du Poker');
  MenuClose(H2, 3);
  MenuClose(H0, 2);
  M := WinCreateMenu(Frame, LongInt(@MenuT));
  Rc[0] := 0; Rc[1] := 0; Rc[2] := CWant; Rc[3] := CHWant;
  Dummy := WinCalcFrameRect(Frame, LongInt(@Rc), 0);
  Fw := Rc[2] - Rc[0]; Fh := Rc[3] - Rc[1];
  Sw := WinQuerySysValue(HWND_DESKTOP, 20); Sh := WinQuerySysValue(HWND_DESKTOP, 21);
  X := (Sw - Fw) Div 2; Y := (Sh - Fh) Div 2;
  If X < 0 Then X := 0;
  If Y < 0 Then Y := Sh - Fh;
  Dummy := WinSetWindowPos(Frame, HWND_TOP, X, Y, Fw, Fh, SWP_SIZE Or SWP_MOVE Or SWP_ZORDER Or SWP_SHOW Or
                           SWP_ACTIVATE);
  SetMarks;
  NewGame;
  Dummy := WinSetFocus(HWND_DESKTOP, Client);
  While WinGetMsg(Hab, LongInt(@Qmsg), 0, 0, 0) <> 0 Do Dummy := WinDispatchMsg(Hab, LongInt(@Qmsg));
  Dummy := WinDestroyWindow(Frame);
END.
