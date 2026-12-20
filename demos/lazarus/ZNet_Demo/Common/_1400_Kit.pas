{$mode delphi}{$H+}
unit _1400_Kit;

{ Shared visual kit for the whole 1400 demo family.

  Every demo in this family is a pair of standalone executables - one server,
  one client - and they all share this vocabulary so the audience sees one
  product line rather than a pile of unrelated samples:

    - light canvas $F2F3F5, white cards, no bevels, no gradients
    - text never below 12pt, Microsoft YaHei UI for prose, Consolas for logs
    - semantic colours only carry meaning: green = live, amber = busy,
      red = failed, grey = idle

  Layout note: controls are positioned by hand and re-laid out in OnResize
  instead of relying on alTop/alClient. Nested align inside a scrolling parent
  produces reversed stacking and clipping, which is exactly what the audience
  notices first when they drag a window edge.

  All user-visible strings are Chinese; code comments and log output that goes
  to a report file stay English as required by the project rules. }

interface

uses
  // LCL port of the Delphi original. No unit here is Windows only: the few
  // Win32 calls the original made directly (BitBlt, GetDC, GetTextMetrics,
  // TEncoding) are replaced by LCL equivalents, so the same source builds on
  // every Lazarus widgetset instead of only on win32.
  SysUtils, Classes, Types, Math,
  LCLType, LCLIntf, LMessages, Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  // SyncObjs MUST come after LCLType: lcltype.pp declares a legacy
  // "TCriticalSection = PtrUInt" alias, and with the order swapped every
  // TCriticalSection field in this unit silently becomes a PtrUInt, which
  // reports as "Illegal qualifier" on .Create / .Enter / .Leave.
  SyncObjs;

const
  // Canvas / ink
  clPageBg    = TColor($00F2F3F5);
  clCardBg    = TColor($00FFFFFF);
  clInk       = TColor($00202020);
  clInkSoft   = TColor($005A5A5A);
  clInkFaint  = TColor($008C8C8C);
  clStroke    = TColor($00E3E5E9);
  clPanelTint = TColor($00EDEFF2);

  // Semantic
  clAccent    = TColor($00C06000);
  clOk        = TColor($003F9A44);
  clWarn      = TColor($000080D0);
  clBad       = TColor($002B39C0);
  clIdle      = TColor($00B4B8BE);

  CFaceUi     = 'Microsoft YaHei UI';
  CFaceMono   = 'Consolas';

{$IFDEF FPC}
type
  /// FPC 3.2 has no TInterlocked, yet every form of this family counts IO
  /// traffic with it on IO threads.
  ///
  /// Supplying the same eight members here keeps all demo sources byte-for-byte
  /// identical on Delphi and FPC: a per-form ifdef would have to be repeated in
  /// a hundred units, and the first one that forgets it stops the whole port.
  /// The bodies are the plain FPC interlocked intrinsics, which are true
  /// lock-free operations on x86_64 - not a simulated lock.
  TInterlocked = class
  public
    class function Increment(var Target: Integer): Integer; overload; static;
    class function Increment(var Target: Int64): Int64; overload; static;
    class function Add(var Target: Integer; const Value: Integer): Integer; overload; static;
    class function Add(var Target: Int64; const Value: Int64): Int64; overload; static;
    class function Exchange(var Target: Integer; const Value: Integer): Integer; overload; static;
    class function Exchange(var Target: Int64; const Value: Int64): Int64; overload; static;
    class function CompareExchange(var Target: Integer;
      const Value, Comparand: Integer): Integer; overload; static;
    class function CompareExchange(var Target: Int64;
      const Value, Comparand: Int64): Int64; overload; static;
  end;
{$ENDIF FPC}

type
  /// A card returns the outer frame plus the inner body strip. Callers place
  /// their own controls inside Body using coordinates relative to the body.
  TCard = record
    Box: TPanel;
    Body: TPanel;
    TitleLabel: TLabel;
    Accent: TShape;
  end;

  /// Cross-thread log sink.
  ///
  /// Command handlers run on IO threads and must not touch a TMemo. Two obvious
  /// routes are closed here: TThread.Queue with an anonymous method does not
  /// compile ("no overloaded version of Queue"), and this RTL ships without
  /// TThreadedQueue. So the lines land in a staging list guarded by a critical
  /// section and the form drains it from its own timer. The visible result is
  /// the same: a line posted from an IO thread shows up within one timer tick.
  TLogPump = class
  private
    FStaging: TStringList;
    FLock: TCriticalSection;
    FMemo: TMemo;
    FMax: Integer;
    FCapacity: Integer;
    FFileName: string;
  public
    constructor Create(AMemo: TMemo; ACapacity: Integer = 4096);
    destructor Destroy; override;
    /// Safe from any thread. Stamps the clock on the way in.
    procedure Post(const S: string);
    /// Main thread only, call it from the UI timer.
    procedure Drain;
    property Memo: TMemo read FMemo write FMemo;
    /// Optional: every line also lands in this file, once per process. The memo
    /// is capped and its accessible text stops at a few thousand characters, so
    /// a run that has to be checked afterwards needs the file.
    property FileName: string read FFileName write FFileName;
  end;

type
  /// One unit of work as both ends of a queue demo see it. The server is the
  /// owner of the truth; a client only ever renders what it was told.
  TJobState = (jsQueued, jsRunning, jsDone, jsCanceled);

  TJobItem = record
    Id: string;
    Caption: string;
    WorkMs: Integer;
    ElapsedMs: Integer;
    State: TJobState;
    StartedTick: Cardinal;
  end;

  TJobItems = array of TJobItem;

function JobStateText(const S: TJobState): string;
function JobStateColor(const S: TJobState): TColor;

/// Turns the layout self audit on. Driven by the UI_AUDIT_LOG environment
/// variable in this unit's initialization, so no form has to call it, and it
/// costs nothing when the variable is not set.
procedure UiAuditStart;

/// Three-column board: waiting / running / finished. Drawn by hand so both the
/// work side and the dispatch side look identical without sharing a form.
/// Queued and running counts, per-item progress and finished durations are read
/// straight off the record, so what the eye sees is what the state says.
/// AEmptyHint is drawn in the middle only when the whole board is empty; it is
/// the sentence that tells a first-time viewer what to do next.
procedure DrawKanban(ACanvas: TCanvas; const R: TRect; const Jobs: array of TJobItem;
  const ANowTick: Cardinal; const AEmptyHint: string);

/// A window timer alone cannot be finer than the system clock tick, which on
/// Windows is about 15.6 ms, and timeBeginPeriod does not help on every machine.
/// Use it only if a 1 ms pump is genuinely needed and remember to pass False on
/// close: the request is machine-wide and must not outlive the demo.
procedure TightTimer(const AEnable: Boolean);

function UiFont(const ASize: Integer; const ABold: Boolean = False;
  const AFace: string = CFaceUi): TFont;

function NewPanel(AOwner: TComponent; AParent: TWinControl; const AAlign: TAlign;
  const AColor: TColor): TPanel;
function NewLabel(AOwner: TComponent; AParent: TWinControl; const AText: string;
  const ASize: Integer; const AColor: TColor; const ABold: Boolean = False): TLabel;
function NewButton(AOwner: TComponent; AParent: TWinControl; const ACaption: string;
  AOnClick: TNotifyEvent; const AAccent: Boolean = False): TButton;
function NewEdit(AOwner: TComponent; AParent: TWinControl; const AText: string): TEdit;
function NewMemo(AOwner: TComponent; AParent: TWinControl): TMemo;
function NewCheck(AOwner: TComponent; AParent: TWinControl; const ACaption: string;
  const AChecked: Boolean): TCheckBox;
function NewStatusDot(AOwner: TComponent; AParent: TWinControl; const AColor: TColor): TShape;

function NewCard(AOwner: TComponent; AParent: TWinControl; const ATitle: string;
  const AHeight: Integer; const AAccentColor: TColor = clAccent): TCard;

/// Re-fit the body strip after the card frame has been resized. Anchors are not
/// used for this: a card created at design width and widened later keeps its
/// first body width, and every child past that edge is silently clipped by the
/// parent window - which is exactly how a button loses half its caption.
procedure FitCardBody(const ACard: TCard);

/// The same re-fit, for cards whose parts live in the .dfm as separate controls
/// (a described window has no TCard record left to pass around).
procedure FitCardPanel(ABox, ABody: TPanel);

/// CardRightX for a card described in the .dfm: widths are measured from the box
/// for the same reason as above.
function CardRightX2(ABox: TPanel; AWidth: Integer;
  const AExtraGap: Integer = 0): Integer;

/// StickToCardRight for a card described in the .dfm.
procedure StickToCardRight2(ABox: TPanel; AControl: TControl;
  const AExtraGap: Integer = 0);

/// Body-coordinate x for a control of width AWidth that should end AExtraGap px
/// short of the card's right inner edge.
///
/// Use this instead of "Body.ClientWidth - X": Body really renders 8 px narrower
/// than Box.ClientWidth - 36 (measured), so the arithmetic version puts controls
/// past the card edge - 1424 was 6 px out, 1427 28 px. The 36 is the two insets
/// NewCard applies: 20 on the left, 16 on the right.
function CardRightX(const ACard: TCard; AWidth: Integer;
  const AExtraGap: Integer = 0): Integer;

/// Place AControl against the card's right inner edge. Call again from the form's
/// resize handler, after FitCardBody: nothing here hooks a resize.
procedure StickToCardRight(const ACard: TCard; AControl: TControl;
  const AExtraGap: Integer = 0);

/// Small filled-bar meter used where a ratio is shown (0..1).
procedure DrawMeter(ACanvas: TCanvas; const R: TRect; const Ratio: Double;
  const AFill, ABg: TColor; const ARadius: Integer = 4);

/// One line of a hand-drawn list. A list drawn this way keeps the same rhythm
/// in every demo of the family, and it costs one TextOut per row instead of a
/// windowed control per row.
type
  TRowItem = record
    Text: string;
    Color: TColor;
    Bold: Boolean;
  end;

/// Normalised line chart. Values may be anything; the vertical scale is the
/// min..max of the sample itself, so a flat line reads flat instead of hugging
/// the floor. AFill paints the area under the curve, ABg the plot background.
procedure DrawSpark(ACanvas: TCanvas; const R: TRect; const Values: array of Double;
  const AFill, ABg: TColor);

/// Fixed-row list. Rows past the bottom edge are dropped, not clipped, so a long
/// list never overdraws the card border.
procedure DrawRows(ACanvas: TCanvas; const R: TRect; const Rows: array of TRowItem;
  const ARowH, APad: Integer; const AEmpty: string);

/// Stamp one line into a log memo without letting it grow without bound.
procedure LogLine(AMemo: TMemo; const AText: string; const AMaxLines: Integer = 500);

// LCL streams an AutoSize TLabel with the height that was current when the form
// was saved, and never re-measures it. A CJK caption is taller than that box, so
// the top strokes of every caption used to be shaved off. Flipping AutoSize once
// forces a fresh measure against the real canvas. Called for every form because
// the defect is widgetset wide, not specific to one page.
procedure FixLabelMetrics(AForm: TCustomForm);

function FmtBytes(const V: Int64): string;
function FmtRate(const Bps: Double): string;
function FmtClock: string;

{ ---------------------------------------------------------------- evidence }

/// Folder of the running executable, with a trailing delimiter.
///
/// Every demo of the family reads and writes only inside this folder, so the
/// exe plus its data files can be copied anywhere and still run. Deriving it
/// from ParamStr(0) - not GetCurrentDir - is the point: the working directory
/// of a shortcut is not the folder the exe lives in.
function ExeFolder: string;

/// "<exe folder>\<exe name><suffix>", e.g. _1400_HelloServer_run.log.
/// The exe name already carries the demo number, so every artefact a demo
/// leaves behind is self-labelling and cannot collide with its neighbour.
function ExeSideFile(const ASuffix: string): string;

/// Full path of the exit log this process writes: <exe>_run.log.
function EvidenceLogPath: string;

/// Opens the exit log now instead of on the first idle tick. Idempotent; the
/// log pump calls it from the main thread so lines posted by IO threads find
/// the sink already built.
procedure EvidenceBegin;

/// Appends one line to the exit log. Safe from IO threads; silent before the
/// log is opened on the first idle tick, so early calls never crash.
procedure EvidenceNote(const S: string);

/// Tells the evidence hook that the demo writes its own exit log. The hook
/// then only takes the screenshot, so two writers never share one file.
procedure EvidenceOwnsLog;

/// Writes <exe>_run.log and <exe>_screen.png. Runs by itself when the main
/// window receives WM_CLOSE; a demo that closes itself may call it first.
procedure EvidenceFinish;

implementation

{$IFDEF FPC}
{ ---------------------------------------------------------- TInterlocked }

class function TInterlocked.Increment(var Target: Integer): Integer;
begin
  Result := InterLockedIncrement(Target);
end;

class function TInterlocked.Increment(var Target: Int64): Int64;
begin
  Result := InterLockedIncrement64(Target);
end;

class function TInterlocked.Add(var Target: Integer; const Value: Integer): Integer;
begin
  Result := InterLockedExchangeAdd(Target, Value) + Value;
end;

class function TInterlocked.Add(var Target: Int64; const Value: Int64): Int64;
begin
  Result := InterLockedExchangeAdd64(Target, Value) + Value;
end;

class function TInterlocked.Exchange(var Target: Integer; const Value: Integer): Integer;
begin
  Result := InterLockedExchange(Target, Value);
end;

class function TInterlocked.Exchange(var Target: Int64; const Value: Int64): Int64;
begin
  Result := InterLockedExchange64(Target, Value);
end;

class function TInterlocked.CompareExchange(var Target: Integer;
  const Value, Comparand: Integer): Integer;
begin
  Result := InterLockedCompareExchange(Target, Value, Comparand);
end;

class function TInterlocked.CompareExchange(var Target: Int64;
  const Value, Comparand: Int64): Int64;
begin
  Result := InterLockedCompareExchange64(Target, Value, Comparand);
end;
{$ENDIF FPC}

{ ------------------------------------------------------------- TLogPump }

constructor TLogPump.Create(AMemo: TMemo; ACapacity: Integer);
begin
  inherited Create;
  FMemo := AMemo;
  FMax := 4096;
  FCapacity := ACapacity;
  FStaging := TStringList.Create;
  FLock := TCriticalSection.Create;
  // Open the evidence sink here, on the main thread, so every line the demo
  // posts afterwards also reaches <exe>_run.log. Post itself is called from IO
  // threads, and creating the sink lazily there would race on GEvLines.
  EvidenceBegin;
end;

destructor TLogPump.Destroy;
begin
  FreeAndNil(FLock);
  FreeAndNil(FStaging);
  inherited Destroy;
end;

procedure TLogPump.Post(const S: string);
var
  line: string;
  fs: TFileStream;
  // UTF8String instead of TEncoding.UTF8.GetBytes: FPC has no TEncoding and the
  // cast below is the same encoding without a temporary byte array per line.
  buf: UTF8String;
begin
  line := FmtClock + '  ' + S;
  // A full staging list drops the oldest line rather than blocking an IO
  // thread: losing a log line is acceptable, stalling the transport is not.
  FLock.Enter;
  try
    if FStaging.Count >= FCapacity then
      FStaging.Delete(0);
    FStaging.Add(line);
    if FFileName <> '' then
      try
        if not FileExists(FFileName) then
          fs := TFileStream.Create(FFileName, fmCreate)
        else
          fs := TFileStream.Create(FFileName, fmOpenWrite or fmShareDenyNone);
        try
          fs.Seek(0, soEnd);
          buf := UTF8String(line + LineEnding);
          if Length(buf) > 0 then
              fs.WriteBuffer(buf[1], Length(buf));
        finally
          fs.Free;
        end;
      except
        // A log file that cannot be written must not take the app down.
        FFileName := '';
      end;
  finally
    FLock.Leave;
  end;
  // Mirror into the evidence log outside FLock: the two locks are then never
  // held at the same time, so a slow disk cannot stall the other side.
  EvidenceNote(S);
end;

procedure TLogPump.Drain;
var
  batch: TStringList;
  i: Integer;
begin
  if FMemo = nil then
    Exit;
  // Swap the staging list under the lock, then touch the memo outside it: the
  // memo belongs to the main thread and holding the lock while it repaints
  // would stall every IO thread for the duration of a repaint.
  batch := TStringList.Create;
  try
    FLock.Enter;
    try
      if FStaging.Count = 0 then
        Exit;
      batch.Assign(FStaging);
      FStaging.Clear;
    finally
      FLock.Leave;
    end;
    for i := 0 to batch.Count - 1 do
      LogLine(FMemo, batch[i], FMax);
  finally
    batch.Free;
  end;
end;

function UiFont(const ASize: Integer; const ABold: Boolean; const AFace: string): TFont;
begin
  Result := TFont.Create;
  Result.Name := AFace;
  Result.Size := ASize;
  Result.Color := clInk;
  if ABold then
    Result.Style := [fsBold];
end;

function NewPanel(AOwner: TComponent; AParent: TWinControl; const AAlign: TAlign;
  const AColor: TColor): TPanel;
begin
  Result := TPanel.Create(AOwner);
  Result.Parent := AParent;
  Result.BevelOuter := bvNone;
  Result.BevelInner := bvNone;
  Result.BorderStyle := bsNone;
  Result.Color := AColor;
  Result.ParentBackground := False;
  Result.ParentColor := False;
  Result.Align := AAlign;
end;

function NewLabel(AOwner: TComponent; AParent: TWinControl; const AText: string;
  const ASize: Integer; const AColor: TColor; const ABold: Boolean): TLabel;
begin
  Result := TLabel.Create(AOwner);
  Result.Parent := AParent;
  Result.AutoSize := True;
  Result.Caption := AText;
  Result.Font.Assign(UiFont(ASize, ABold));
  Result.Font.Color := AColor;
  Result.Transparent := True;
end;

function NewButton(AOwner: TComponent; AParent: TWinControl; const ACaption: string;
  AOnClick: TNotifyEvent; const AAccent: Boolean): TButton;
begin
  Result := TButton.Create(AOwner);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  Result.Font.Assign(UiFont(12, AAccent));
  Result.Height := 36;
  Result.Width := 132;
  Result.OnClick := AOnClick;
  Result.TabStop := True;
end;

function NewEdit(AOwner: TComponent; AParent: TWinControl; const AText: string): TEdit;
begin
  Result := TEdit.Create(AOwner);
  Result.Parent := AParent;
  Result.Text := AText;
  Result.Font.Assign(UiFont(12));
  Result.Height := 32;
  Result.Width := 140;
end;

function NewMemo(AOwner: TComponent; AParent: TWinControl): TMemo;
begin
  Result := TMemo.Create(AOwner);
  Result.Parent := AParent;
  // 12 pt, matching the page rule: the log is body text, not a caption.
  Result.Font.Assign(UiFont(12, False, CFaceMono));
  Result.Color := TColor($00FCFCFC);
  // Wrap and scroll vertically only. A horizontal scrollbar hid the tail of every
  // long line and made a log panel read like a broken table.
  Result.ScrollBars := ssVertical;
  Result.WordWrap := True;
  Result.BorderStyle := bsNone;
end;

function NewCheck(AOwner: TComponent; AParent: TWinControl; const ACaption: string;
  const AChecked: Boolean): TCheckBox;
begin
  Result := TCheckBox.Create(AOwner);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  Result.Checked := AChecked;
  Result.Font.Assign(UiFont(12));
  Result.Height := 26;
end;

function NewStatusDot(AOwner: TComponent; AParent: TWinControl; const AColor: TColor): TShape;
begin
  Result := TShape.Create(AOwner);
  Result.Parent := AParent;
  Result.Shape := stCircle;
  Result.Brush.Color := AColor;
  Result.Pen.Color := AColor;
  Result.Width := 12;
  Result.Height := 12;
end;

function NewCard(AOwner: TComponent; AParent: TWinControl; const ATitle: string;
  const AHeight: Integer; const AAccentColor: TColor): TCard;
const
  CTitleStrip = 42;
begin
  Result.Box := TPanel.Create(AOwner);
  Result.Box.Parent := AParent;
  Result.Box.Align := alNone;
  Result.Box.BevelOuter := bvNone;
  Result.Box.BorderStyle := bsNone;
  Result.Box.Color := clCardBg;
  Result.Box.Height := AHeight;
  Result.Box.Width := 640;
  Result.Box.ParentBackground := False;

  // Left accent bar marks the category; it spans the title strip only so it
  // reads as a label rather than a decorative border.
  Result.Accent := TShape.Create(AOwner);
  Result.Accent.Parent := Result.Box;
  Result.Accent.SetBounds(0, 0, 4, CTitleStrip);
  Result.Accent.Shape := stRectangle;
  Result.Accent.Brush.Color := AAccentColor;
  Result.Accent.Pen.Color := AAccentColor;

  Result.TitleLabel := TLabel.Create(AOwner);
  Result.TitleLabel.Parent := Result.Box;
  Result.TitleLabel.AutoSize := True;
  Result.TitleLabel.Left := 20;
  Result.TitleLabel.Top := 12;
  Result.TitleLabel.Caption := ATitle;
  Result.TitleLabel.Font.Assign(UiFont(13, True));
  Result.TitleLabel.Font.Color := clInk;
  Result.TitleLabel.Transparent := True;

  // Body starts below the title strip and is inset horizontally so any control
  // placed at x = 0 lines up with the title at x = 20.
  //
  // The body runs the full height under the strip on purpose: every page in the
  // 1400 family lays its controls out against this rule, and an extra bottom
  // inset (tried in this round) pushed the last line of text out of the cards on
  // the pages that position content from code. Do not shrink it again without
  // re-running the per-page audit first.
  Result.Body := TPanel.Create(AOwner);
  Result.Body.Parent := Result.Box;
  Result.Body.Align := alNone;
  Result.Body.BevelOuter := bvNone;
  Result.Body.BorderStyle := bsNone;
  Result.Body.Color := clCardBg;
  Result.Body.ParentBackground := False;
  Result.Body.SetBounds(20, CTitleStrip, Result.Box.ClientWidth - 36,
    Result.Box.ClientHeight - CTitleStrip);
end;

procedure FitCardBody(const ACard: TCard);
begin
  if (ACard.Box = nil) or (ACard.Body = nil) then
    Exit;
  // 20 = left inset that lines the body up with the title text, 42 = title strip.
  ACard.Body.SetBounds(20, 42, ACard.Box.ClientWidth - 36,
    ACard.Box.ClientHeight - 42);
end;

procedure FitCardPanel(ABox, ABody: TPanel);
begin
  if (ABox = nil) or (ABody = nil) then
    Exit;
  ABody.SetBounds(20, 42, ABox.ClientWidth - 36, ABox.ClientHeight - 42);
end;

function CardRightX2(ABox: TPanel; AWidth: Integer;
  const AExtraGap: Integer = 0): Integer;
begin
  if (ABox = nil) or (AWidth < 0) then
    Exit(0);
  Result := ABox.ClientWidth - 36 - AWidth - AExtraGap;
  if Result < 0 then
    Result := 0;
end;

procedure StickToCardRight2(ABox: TPanel; AControl: TControl;
  const AExtraGap: Integer = 0);
begin
  if (ABox = nil) or (AControl = nil) then
    Exit;
  AControl.Left := CardRightX2(ABox, AControl.Width, AExtraGap);
end;

function CardRightX(const ACard: TCard; AWidth: Integer;
  const AExtraGap: Integer = 0): Integer;
begin
  if (ACard.Box = nil) or (AWidth < 0) then
    Exit(0);
  // AWidth = 0 is legal and means "the x of the inner edge itself", which is what
  // a label that must fill the rest of the row needs.
  // Measured from Box, never from Body: Body.ClientWidth comes back 8 px short of
  // Box.ClientWidth - 36, and that 8 px is what turns a flush button into an
  // overhanging one.
  Result := ACard.Box.ClientWidth - 36 - AWidth - AExtraGap;
  if Result < 0 then
    Result := 0;
end;

procedure StickToCardRight(const ACard: TCard; AControl: TControl;
  const AExtraGap: Integer = 0);
begin
  if (ACard.Box = nil) or (AControl = nil) then
    Exit;
  AControl.Left := CardRightX(ACard, AControl.Width, AExtraGap);
end;

procedure DrawMeter(ACanvas: TCanvas; const R: TRect; const Ratio: Double;
  const AFill, ABg: TColor; const ARadius: Integer);
var
  w: Integer;
  rr: TRect;
begin
  ACanvas.Brush.Color := ABg;
  ACanvas.Pen.Color := ABg;
  ACanvas.RoundRect(R.Left, R.Top, R.Right, R.Bottom, ARadius * 2, ARadius * 2);
  w := Round((R.Right - R.Left) * EnsureRange(Ratio, 0, 1));
  if w > 1 then
    begin
      rr := Rect(R.Left, R.Top, R.Left + w, R.Bottom);
      ACanvas.Brush.Color := AFill;
      ACanvas.Pen.Color := AFill;
      ACanvas.RoundRect(rr.Left, rr.Top, rr.Right, rr.Bottom, ARadius * 2, ARadius * 2);
    end;
end;

procedure DrawSpark(ACanvas: TCanvas; const R: TRect; const Values: array of Double;
  const AFill, ABg: TColor);
var
  i, n, x, y: Integer;
  mn, mx, v: Double;
  pts, area: array of TPoint;
begin
  ACanvas.Brush.Color := ABg;
  ACanvas.Pen.Color := ABg;
  ACanvas.FillRect(R);

  n := Length(Values);
  if (n < 2) or (R.Right - R.Left < 8) or (R.Bottom - R.Top < 8) then
    Exit;

  mn := Values[0];
  mx := mn;
  for i := 1 to n - 1 do
    begin
      if Values[i] < mn then
        mn := Values[i];
      if Values[i] > mx then
        mx := Values[i];
    end;
  if mx - mn < 1E-9 then
    begin
      mn := mn - 0.5;
      mx := mx + 0.5;
    end;

  SetLength(pts, n);
  SetLength(area, n + 2);
  for i := 0 to n - 1 do
    begin
      x := R.Left + MulDiv(R.Right - R.Left - 1, i, n - 1);
      v := (Values[i] - mn) / (mx - mn);
      y := R.Bottom - 2 - Round((R.Bottom - R.Top - 5) * v);
      pts[i] := Point(x, y);
      area[i] := Point(x, y);
    end;
  area[n] := Point(R.Right - 1, R.Bottom - 1);
  area[n + 1] := Point(R.Left, R.Bottom - 1);

  ACanvas.Brush.Color := AFill;
  ACanvas.Pen.Color := AFill;
  ACanvas.Polygon(area);

  ACanvas.Pen.Width := 2;
  ACanvas.Polyline(pts);
  ACanvas.Pen.Width := 1;
end;

procedure DrawRows(ACanvas: TCanvas; const R: TRect; const Rows: array of TRowItem;
  const ARowH, APad: Integer; const AEmpty: string);
var
  i, y, h: Integer;
  f: TFont;
begin
  ACanvas.Brush.Color := clCardBg;
  ACanvas.Pen.Color := clCardBg;
  ACanvas.FillRect(R);

  if Length(Rows) = 0 then
    begin
      f := UiFont(11);
      try
        ACanvas.Font.Assign(f);
        ACanvas.Font.Color := clInkFaint;
        ACanvas.TextOut(R.Left + APad, R.Top + APad, AEmpty);
      finally
        f.Free;
      end;
      Exit;
    end;

  y := R.Top + APad;
  for i := 0 to High(Rows) do
    begin
      if y + ARowH > R.Bottom then
        Break;
      f := UiFont(11, Rows[i].Bold);
      try
        ACanvas.Font.Assign(f);
      finally
        f.Free;
      end;
      ACanvas.Font.Color := Rows[i].Color;
      h := ACanvas.TextHeight('国');
      ACanvas.TextOut(R.Left + APad, y + (ARowH - h) div 2, Rows[i].Text);
      Inc(y, ARowH);
    end;
end;

function JobStateText(const S: TJobState): string;
begin
  case S of
    jsQueued: Result := '排队';
    jsRunning: Result := '执行中';
    jsDone: Result := '完成';
  else
    Result := '已取消';
  end;
end;

function JobStateColor(const S: TJobState): TColor;
begin
  case S of
    jsQueued: Result := clIdle;
    jsRunning: Result := clWarn;
    jsDone: Result := clOk;
  else
    Result := clBad;
  end;
end;

var
  GKanTitle: TFont = nil;
  GKanItem: TFont = nil;
  GKanNote: TFont = nil;

function KanFont(var F: TFont; const ASize: Integer;
  const ABold: Boolean = False): TFont;
begin
  if F = nil then
    F := UiFont(ASize, ABold);
  Result := F;
end;

procedure DrawJobCard(ACanvas: TCanvas; const R: TRect; const J: TJobItem;
  const ACompact: Boolean);
var
  sub: string;
  ratio: Double;
  bar: TRect;
  tw, ty: Integer;
begin
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := clPanelTint;
  ACanvas.Pen.Color := clStroke;
  ACanvas.RoundRect(R.Left, R.Top, R.Right, R.Bottom, 8, 8);

  // Colour carries the state; the caption stays ink so the eye reads names
  // first and status second.
  ACanvas.Brush.Color := JobStateColor(J.State);
  ACanvas.Pen.Color := JobStateColor(J.State);
  ACanvas.RoundRect(R.Left + 6, R.Top + 7, R.Left + 10, R.Bottom - 7, 4, 4);

  case J.State of
    jsQueued: sub := Format('%d ms 待做', [J.WorkMs]);
    jsRunning: sub := Format('%.1f / %.1f s', [J.ElapsedMs / 1000, J.WorkMs / 1000]);
    jsDone: sub := Format('%d ms 完成', [J.ElapsedMs]);
  else
    sub := '提交者撤回';
  end;

  ACanvas.Brush.Style := bsClear;
  ACanvas.Font.Assign(KanFont(GKanItem, 12, True));
  ACanvas.Font.Color := clInk;

  if ACompact then
    begin
      // Short cards keep one line: squeezing two lines into 34 px cuts the
      // descenders and the card starts to look broken.
      ty := R.Top + ((R.Bottom - R.Top) - ACanvas.TextHeight('Ag')) div 2;
      ACanvas.TextOut(R.Left + 20, ty, J.Caption);
      ACanvas.Font.Assign(KanFont(GKanNote, 11));
      ACanvas.Font.Color := clInkFaint;
      tw := ACanvas.TextWidth(sub);
      ACanvas.TextOut(R.Right - 14 - tw, ty + 2, sub);
    end
  else
    begin
      ACanvas.TextOut(R.Left + 20, R.Top + 3, J.Caption);
      ACanvas.Font.Assign(KanFont(GKanNote, 11));
      ACanvas.Font.Color := clInkFaint;
      ACanvas.TextOut(R.Left + 20, R.Top + 18, sub);
      if J.State = jsRunning then
        begin
          ratio := 0;
          if J.WorkMs > 0 then
            ratio := EnsureRange(J.ElapsedMs / J.WorkMs, 0, 1);
          bar := Rect(R.Left + 20, R.Bottom - 6, R.Right - 14, R.Bottom - 2);
          ACanvas.Brush.Style := bsSolid;
          DrawMeter(ACanvas, bar, ratio, clWarn, clStroke, 2);
          ACanvas.Brush.Style := bsClear;
        end;
    end;
  ACanvas.Brush.Style := bsSolid;
end;

procedure DrawKanban(ACanvas: TCanvas; const R: TRect; const Jobs: array of TJobItem;
  const ANowTick: Cardinal; const AEmptyHint: string);
const
  CColGap = 12;
  CItemHMax = 44;
  CItemHMin = 30;
  CItemGap = 6;
  CHeadH = 28;
  CFootH = 18;
var
  colW, i, y, capacity, shown, hidden, space, itemH, skipped: Integer;
  counts: array[0..2] of Integer;
  x, col: Integer;
  J: TJobItem;
  titles: array[0..2] of string;
  dots: array[0..2] of TColor;
  head: string;
begin
  // Count first: the header numbers must agree with the cards below them.
  counts[0] := 0;
  counts[1] := 0;
  counts[2] := 0;
  for i := 0 to High(Jobs) do
    case Jobs[i].State of
      jsQueued: Inc(counts[0]);
      jsRunning: Inc(counts[1]);
    else
      Inc(counts[2]);
    end;

  dots[0] := clIdle;
  dots[1] := clWarn;
  dots[2] := clOk;
  titles[0] := '排队';
  titles[1] := '执行中';
  titles[2] := '已结束';

  colW := (R.Right - R.Left - 2 * CColGap) div 3;
  space := R.Bottom - R.Top - CHeadH;

  // Drawn before the columns so the three headers still sit on top; the hint
  // lives in the middle of the empty area where the eye lands first.
  if High(Jobs) < 0 then
    begin
      ACanvas.Font.Assign(KanFont(GKanNote, 12));
      ACanvas.Font.Color := clInkFaint;
      ACanvas.Brush.Style := bsClear;
      ACanvas.TextOut(R.Left + ((R.Right - R.Left) - ACanvas.TextWidth(AEmptyHint)) div 2,
        R.Top + (R.Bottom - R.Top) div 2, AEmptyHint);
    end;

  for col := 0 to 2 do
    begin
      x := R.Left + col * (colW + CColGap);

      // Cards shrink instead of disappearing: a queue of 8 collapsing to 2
      // cards plus a note looks like lost work, not like a tidy board.
      itemH := CItemHMax;
      if counts[col] > 0 then
        itemH := EnsureRange((space - counts[col] * CItemGap) div counts[col],
          CItemHMin, CItemHMax);
      capacity := (space + CItemGap) div (itemH + CItemGap);
      // Reserve a line for the overflow note only when something will not fit,
      // so a full column never ends with a half-clipped card.
      if capacity < counts[col] then
        capacity := (space - CFootH) div (itemH + CItemGap);
      if capacity < 0 then
        capacity := 0;
      hidden := counts[col] - capacity;
      if hidden < 0 then
        hidden := 0;

      head := Format('%s · %d', [titles[col], counts[col]]);

      ACanvas.Brush.Style := bsSolid;
      ACanvas.Brush.Color := dots[col];
      ACanvas.Pen.Color := dots[col];
      ACanvas.Ellipse(x, R.Top + 9, x + 8, R.Top + 17);

      ACanvas.Font.Assign(KanFont(GKanTitle, 12, True));
      ACanvas.Font.Color := clInkSoft;
      ACanvas.Brush.Style := bsClear;
      ACanvas.TextOut(x + 14, R.Top + 4, head);

      y := R.Top + CHeadH;

      // An empty column says so instead of leaving a hole: a blank area reads
      // as "not drawn yet", a single faint word reads as "nothing here".
      if (counts[col] = 0) and (High(Jobs) >= 0) then
        begin
          ACanvas.Font.Assign(KanFont(GKanNote, 11));
          ACanvas.Font.Color := clInkFaint;
          ACanvas.Brush.Style := bsClear;
          ACanvas.TextOut(x + 4, y + 2, '空着');
        end;

      shown := 0;
      // The finished column shows its tail: on a live board the newest
      // arrivals are the ones worth watching, and an older card that just got
      // cancelled would otherwise never be visible.
      skipped := 0;
      if hidden > 0 then
        begin
          if col = 2 then
            begin
              skipped := hidden;
              y := R.Top + CHeadH + CFootH;
              ACanvas.Font.Assign(KanFont(GKanNote, 11));
              ACanvas.Font.Color := clInkFaint;
              ACanvas.Brush.Style := bsClear;
              ACanvas.TextOut(x + 4, R.Top + CHeadH + 2,
                Format('前 %d 个没列出来', [hidden]));
            end;
        end;

      for i := 0 to High(Jobs) do
        begin
          J := Jobs[i];
          if col = 0 then
            begin
              if J.State <> jsQueued then
                Continue;
            end
          else if col = 1 then
            begin
              if J.State <> jsRunning then
                Continue;
            end
          else
            begin
              if (J.State <> jsDone) and (J.State <> jsCanceled) then
                Continue;
            end;

          if skipped > 0 then
            begin
              Dec(skipped);
              Continue;
            end;

          if shown >= capacity then
            Break;

          DrawJobCard(ACanvas, Rect(x, y, x + colW, y + itemH), J, itemH < 40);
          Inc(y, itemH + CItemGap);
          Inc(shown);
        end;

      if (hidden > 0) and (col <> 2) then
        begin
          ACanvas.Font.Assign(KanFont(GKanNote, 11));
          ACanvas.Font.Color := clInkFaint;
          ACanvas.Brush.Style := bsClear;
          ACanvas.TextOut(x + 4, R.Bottom - CFootH + 2, Format('还有 %d 个', [hidden]));
        end;
    end;
end;

const
  // Windows edit-control messages. TControl.Perform is portable; these two
  // numbers are only acted upon by widgetsets that own a native edit control,
  // and are ignored elsewhere, which is why they are declared here instead of
  // pulling the Windows unit into a shared unit.
  CEM_GETFIRSTVISIBLELINE = $00CE;
  CEM_SCROLLCARET         = $00B7;
  // WM_CLOSE. The LCL win32 widgetset delivers the native value straight to
  // TWinControl.WindowProc, which is where the evidence hook sits.
  CWM_CLOSE               = $0010;

var
  // One scratch bitmap for text metrics. A per-call bitmap would allocate a
  // device context for every log line, and the log is written hundreds of
  // times per second on the load demos.
  GMetricsBmp: TBitmap = nil;

function MeasureLineHeight(AFont: TFont): Integer;
begin
  if GMetricsBmp = nil then
    GMetricsBmp := TBitmap.Create;
  GMetricsBmp.Canvas.Font.Assign(AFont);
  Result := GMetricsBmp.Canvas.TextHeight('Hg');
  if Result <= 0 then
    Result := 16;
end;

procedure LogLine(AMemo: TMemo; const AText: string; const AMaxLines: Integer);
var
  follow: Boolean;
  first, lineH, visible, total: Integer;
  i, keep: Integer;
  batch: TStringList;
begin
  if AMemo = nil then
    Exit;
  // Follow the tail only when the viewer is already at the tail. A resize makes
  // the control jump back to line 0 and stop following, which reads as "the log
  // froze" in a demo whose whole point is that it keeps moving. When the viewer
  // has scrolled up on purpose, leave the caret alone.
  // TMemo offers no Canvas, so the line height is measured through the scratch
  // bitmap with the memo's own font assigned; a guessed constant would be off on
  // a 150% display.
  total := AMemo.Lines.Count;
  first := AMemo.Perform(CEM_GETFIRSTVISIBLELINE, 0, 0);
  lineH := MeasureLineHeight(AMemo.Font);
  visible := AMemo.ClientHeight div lineH;
  follow := (first + visible) >= (total - 1);

  // Trim from the top before inserting: appending first and trimming after
  // makes a long run flicker and lose the caret position.
  //
  // The trim is done in one block, not one line per append. A TMemo that is
  // already at its cap re-lays out its whole text for every Delete(0), so a
  // per-line trim turns each log line into a multi-hundred-millisecond stall
  // once the window fills up; that stall lands on whichever thread writes the
  // next line and used to read as a network or server slowdown in the sync
  // timings. Dropping half the buffer in one Assign keeps the window bounded
  // with one re-layout per buffer instead of one per line.
  if AMemo.Lines.Count >= AMaxLines then
    begin
      keep := AMaxLines div 2;
      if keep < 16 then
        keep := 16;
      batch := TStringList.Create;
      try
        batch.BeginUpdate;
        try
          for i := AMemo.Lines.Count - keep to AMemo.Lines.Count - 1 do
            if i >= 0 then
                batch.Add(AMemo.Lines[i]);
        finally
          batch.EndUpdate;
        end;
        AMemo.Lines.Assign(batch);
      finally
        batch.Free;
      end;
    end;
  AMemo.Lines.Add(AText);
  if follow then
    begin
      AMemo.SelStart := AMemo.GetTextLen;
      AMemo.SelLength := 0;
      AMemo.Perform(CEM_SCROLLCARET, 0, 0);
      // SCROLLCARET alone stops as soon as the caret is "visible", which with
      // word wrap leaves the tail of a long line below the bottom edge. Pinning
      // the view to the last line is what makes the newest entry readable.
      AMemo.Perform(LM_VSCROLL, SB_BOTTOM, 0);
    end;
end;

function FmtBytes(const V: Int64): string;
const
  CUnits: array[0..4] of string = ('B', 'KB', 'MB', 'GB', 'TB');
var
  d: Double;
  i: Integer;
begin
  d := V;
  i := 0;
  while (d >= 1024) and (i < High(CUnits)) do
    begin
      d := d / 1024;
      Inc(i);
    end;
  if i = 0 then
    Result := Format('%.0f %s', [d, CUnits[i]])
  else
    Result := Format('%.2f %s', [d, CUnits[i]]);
end;

function FmtRate(const Bps: Double): string;
begin
  Result := FmtBytes(Round(Bps)) + '/s';
end;

function FmtClock: string;
begin
  Result := FormatDateTime('hh:nn:ss', Now);
end;

{$IFDEF MSWINDOWS}
function timeBeginPeriod(uPeriod: Cardinal): Cardinal; stdcall;
  external 'winmm.dll' name 'timeBeginPeriod';
function timeEndPeriod(uPeriod: Cardinal): Cardinal; stdcall;
  external 'winmm.dll' name 'timeEndPeriod';
{$ENDIF MSWINDOWS}

procedure TightTimer(const AEnable: Boolean);
begin
{$IFDEF MSWINDOWS}
  if AEnable then
    timeBeginPeriod(1)
  else
    timeEndPeriod(1);
{$ELSE MSWINDOWS}
  // The 1 ms system timer is a Win32 facility. Other widgetsets already run
  // their own event loop at a finer granularity, so this stays a no-op there.
  if AEnable then
    ;
{$ENDIF MSWINDOWS}
end;

{ ---- layout self audit ---------------------------------------------------
  TLabel and TImage are graphic controls: they have no window handle, so a
  probe that walks child windows cannot see them. A label whose bottom edge
  drops below its parent panel is sliced by the panel and nobody notices until
  a human looks at the screenshot.

  Two checks, both of which show up as "text cut by the card border" on screen:
    1 CLIP   the control's rect is not fully inside its parent's client area;
    2 WIDE   the caption does not fit the control's own width (text truncated
             inside the label, which the panel cannot clip but the user sees).
  Walking VCL objects sees every control, which is why this lives in the
  shared unit instead of in an external tool. }

type
  TUiAuditTimer = class(TTimer)
  public
    procedure Fire(Sender: TObject);
  end;

var
  GUiAuditTimer: TUiAuditTimer = nil;
  GUiAuditCanvas: TBitmap = nil;

procedure UiAuditOne(ACtl: TControl; AParent: TWinControl; ALines: TStrings); forward;

procedure UiAuditWalk(AParent: TWinControl; ALines: TStrings);
var
  i, j: Integer;
  a, b: TControl;
  ra, rb: TRect;
  function IsInk(C: TControl): Boolean;
  begin
    // Only controls that draw text or take a click are compared. Panels,
    // shapes and images legitimately sit behind their siblings.
    Result := C.Visible and ((C is TLabel) or (C is TButton) or
      (C is TEdit) or (C is TComboBox) or (C is TMemo) or (C is TListBox));
  end;
begin
  for i := 0 to AParent.ControlCount - 1 do
    UiAuditOne(AParent.Controls[i], AParent, ALines);

  // Sibling overlap. Two ink controls sharing pixels means one of them is
  // covering the other: on screen that reads as smeared text or a button that
  // cannot be clicked, and no single-control check can see it.
  for i := 0 to AParent.ControlCount - 2 do
    begin
      a := AParent.Controls[i];
      if not IsInk(a) then
        Continue;
      ra := a.BoundsRect;
      for j := i + 1 to AParent.ControlCount - 1 do
        begin
          b := AParent.Controls[j];
          if not IsInk(b) then
            Continue;
          rb := b.BoundsRect;
          // A 2px grace keeps touching borders from counting as an overlap.
          if (ra.Left + 2 < rb.Right) and (rb.Left + 2 < ra.Right) and
             (ra.Top + 2 < rb.Bottom) and (rb.Top + 2 < ra.Bottom) then
            ALines.Add(Format('OVER|%s|%s|%s', [a.Name, b.Name, AParent.Name]));
        end;
    end;
end;

procedure UiAuditOne(ACtl: TControl; AParent: TWinControl; ALines: TStrings);
var
  overB, overR, needW, inkTop, inkH: Integer;
  cap: string;
begin
  // A scrolling parent is supposed to have children taller than the viewport.
  if ACtl is TScrollBox then
    begin
      UiAuditWalk(TWinControl(ACtl), ALines);
      Exit;
    end;

  if ACtl.Visible and (AParent <> nil) then
    begin
      // A label's box is usually bigger than the line it draws: a 32px box for
      // a 17px line, centred. Measuring the box would report "clipped" on
      // pages where nothing is actually cut, so measure the ink instead.
      inkTop := ACtl.Top;
      inkH := ACtl.Height;
      if ACtl is TLabel then
        begin
          GUiAuditCanvas.Canvas.Font.Assign(TLabel(ACtl).Font);
          inkH := GUiAuditCanvas.Canvas.TextHeight('Hg');
          case TLabel(ACtl).Layout of
            tlCenter: inkTop := ACtl.Top + (ACtl.Height - inkH) div 2;
            tlBottom: inkTop := ACtl.Top + ACtl.Height - inkH;
          end;
        end;

      overB := inkTop + inkH - AParent.ClientHeight;
      overR := ACtl.Left + ACtl.Width - AParent.ClientWidth;
      if (overB > 1) or (overR > 1) then
        ALines.Add(Format('CLIP|%s|%s|%s|down=%d|right=%d',
          [ACtl.ClassName, ACtl.Name, AParent.Name, overB, overR]));

      if (ACtl is TLabel) and (TLabel(ACtl).AutoSize = False) then
        begin
          cap := TLabel(ACtl).Caption;
          if (cap <> '') and (Pos(#13, cap) = 0) then
            begin
              GUiAuditCanvas.Canvas.Font.Assign(TLabel(ACtl).Font);
              needW := GUiAuditCanvas.Canvas.TextWidth(cap);
              if needW > ACtl.Width + 2 then
                ALines.Add(Format('WIDE|TLabel|%s|need=%d|have=%d|%s',
                  [ACtl.Name, needW, ACtl.Width, cap]));
            end;
        end;
    end;

  if ACtl is TWinControl then
    UiAuditWalk(TWinControl(ACtl), ALines);
end;

procedure TUiAuditTimer.Fire(Sender: TObject);
var
  L: TStringList;
  i: Integer;
  dir, target: string;
begin
  Enabled := False;
  L := TStringList.Create;
  try
    for i := 0 to Screen.FormCount - 1 do
      begin
        // Both sizes: a form whose outer size differs from its client size by
        // more than the border is being resized by something other than the
        // designer, and that is worth seeing in the audit file.
        L.Add(Format('FORM|%s|client=%dx%d|outer=%dx%d|work=%dx%d|ppi=%d/%d|scaled=%d',
          [Screen.Forms[i].Name,
           Screen.Forms[i].ClientWidth, Screen.Forms[i].ClientHeight,
           Screen.Forms[i].Width, Screen.Forms[i].Height,
           Screen.WorkAreaWidth, Screen.WorkAreaHeight,
           Screen.Forms[i].PixelsPerInch, Screen.PixelsPerInch,
           Ord(Screen.Forms[i].Scaled)]));
        UiAuditWalk(Screen.Forms[i], L);
      end;
    dir := GetEnvironmentVariable('UI_AUDIT_LOG');
    if (dir <> '') and DirectoryExists(dir) then
      begin
        target := IncludeTrailingPathDelimiter(dir) +
          ChangeFileExt(ExtractFileName(ParamStr(0)), '') + '_audit.txt';
        L.SaveToFile(target);
      end;
  finally
    L.Free;
  end;
end;

procedure UiAuditStart;
begin
  if GUiAuditTimer <> nil then
    Exit;
  GUiAuditCanvas := TBitmap.Create;
  GUiAuditTimer := TUiAuditTimer.Create(nil);
  GUiAuditTimer.Interval := 1200;
  GUiAuditTimer.OnTimer := GUiAuditTimer.Fire;
end;

{ ---------------------------------------------------------------- evidence }

var
  GEvLock: TCriticalSection = nil;
  GEvLines: TStringList = nil;
  /// Open handle behind EvidenceAppendRaw. Kept open for the whole run so the
  /// per-line cost is a write, not an open/close, and every line is on disk the
  /// moment it is produced.
  GEvFile: TFileStream = nil;
  GEvLogPath: string = '';
  GEvShotPath: string = '';
  GEvOwnLog: Boolean = False;
  GEvFinished: Boolean = False;
  /// Tail from -ev=<tail>, empty for a normal single instance. It goes between
  /// the exe name and the evidence suffix, so two copies of the same exe can
  /// both keep a run log and a screenshot.
  GEvSuffix: string = '';

  GEvTimer: TTimer = nil;

  /// <exe><-ev tail><suffix>. Evidence files only: data files a demo reads keep
  /// their plain ExeSideFile names, so the "copy the exe plus its files
  /// anywhere" rule still holds.
  function EvidenceName(const ASuffix: string): string;
  begin
    Result := ExeFolder + ChangeFileExt(ExtractFileName(ParamStr(0)), '') +
      GEvSuffix + ASuffix;
  end;

type
  /// Installs the evidence hook on the first idle tick.
  ///
  /// A timer, not the unit's initialization: this unit is initialised before
  /// Forms has finished creating Application, and reading MainForm from
  /// initialization would dereference a half-built object.
  TEvidenceTimer = class(TTimer)
  public
    constructor Create(AOwner: TComponent); override;
    procedure Fire(Sender: TObject);
    /// Replacement for the Delphi Application.OnMessage hook.
    ///
    /// LCL has no Application.OnMessage, so the hook is chained onto the main
    /// form's WindowProc instead: the previous method is kept and called after
    /// ours, which leaves every message the form already handled untouched.
    procedure HookedWindowProc(var Message: TLMessage);
    /// Logs an unhandled exception into the run log and writes it out at once.
    ///
    /// A demo that dies silently is worse than one that dies loudly: the run log
    /// is the only evidence a headless run leaves, and an exception that never
    /// reaches it makes a failed run look like a quiet success.
    procedure HandleException(Sender: TObject; E: Exception);
  end;

var
  GEvOldWndProc: TWndMethod = nil;
  GEvHookedForm: TForm = nil;

constructor TEvidenceTimer.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Interval := 700;
  OnTimer := Fire;
end;

function ExeFolder: string;
begin
  // ParamStr(0), not GetCurrentDir: the shortcut's "start in" folder is not
  // where the exe lives, and a demo must never depend on it.
  Result := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
end;

function ExeSideFile(const ASuffix: string): string;
begin
  Result := ExeFolder + ChangeFileExt(ExtractFileName(ParamStr(0)), '') + ASuffix;
end;

function EvidenceLogPath: string;
begin
  if GEvLogPath <> '' then
    Result := GEvLogPath
  else
    Result := EvidenceName('_run.log');
end;

procedure EvidenceOwnsLog;
begin
  GEvOwnLog := True;
end;

/// Appends one already formatted line to the run log on disk.
///
/// Called from inside EvidenceNote's lock, so the file order is the call order.
/// Append instead of rewrite: a demo that freezes - a click handler waiting on a
/// peer that died, for instance - never reaches EvidenceFinish, and a buffered
/// log would die with it. With the line on disk the freeze is still diagnosable
/// from the outside, which is the whole point of leaving a log behind.
procedure EvidenceAppendRaw(const ALine: string);
var
  u: UTF8String;
begin
  if GEvLogPath = '' then
    Exit;
  try
    // One handle for the whole run, not one per line: a chatty demo (the log
    // hubs write hundreds of lines) would otherwise pay an open/close per line.
    if GEvFile = nil then
      GEvFile := TFileStream.Create(GEvLogPath, fmCreate or fmShareDenyNone);
    // Length() on a UnicodeString counts characters, WriteBuffer needs bytes,
    // so every line goes through UTF8String first.
    u := UTF8String(ALine + #13#10);
    if Length(u) > 0 then
        GEvFile.WriteBuffer(u[1], Length(u));
  except
    // A log that cannot be written must never mask the demo's own failure.
  end;
end;

procedure EvidenceNote(const S: string);
var
  line: string;
begin
  if GEvOwnLog or (GEvLines = nil) or (GEvLock = nil) then
    Exit;
  GEvLock.Enter;
  try
    // A runaway demo must not fill the disk with its own log.
    if GEvLines.Count < 20000 then
      begin
        line := FmtClock + '  ' + S;
        GEvLines.Add(line);
        if not GEvFinished then
            EvidenceAppendRaw(line);
      end;
  finally
    GEvLock.Leave;
  end;
end;

/// Notes are already on disk line by line, so there is nothing to flush while the
/// append handle is open. Only a run that never opened the handle (nothing was
/// noted yet) needs the rewrite, and it can only happen before the first note.
procedure EvidenceFlush;
begin
  if GEvOwnLog or (GEvLines = nil) or (GEvLogPath = '') then
    Exit;
  if GEvFile <> nil then
    Exit;
  try
    GEvLines.SaveToFile(GEvLogPath);
  except
    // A log that cannot be written must never mask the original failure.
  end;
end;

/// Closes the streaming handle so the final rewrite owns the file alone.
procedure EvidenceCloseRaw;
begin
  if GEvFile <> nil then
    FreeAndNil(GEvFile);
end;

procedure EvidenceBegin;
var
  i: Integer;
  arg: string;
begin
  if GEvLines <> nil then
    Exit;
  GEvLock := TCriticalSection.Create;
  GEvLines := TStringList.Create;
  // Two copies of the same exe (1406/1407 are meant to run that way) would
  // otherwise write the same <exe>_run.log and the last one to exit would erase
  // the other's evidence. -ev=<tail> gives each copy its own file. A single
  // instance keeps the plain name, which is what the naming rule asks for.
  GEvSuffix := '';
  for i := 1 to ParamCount do
    begin
      arg := ParamStr(i);
      if Copy(arg, 1, 4) = '-ev=' then
        GEvSuffix := Copy(arg, 5, MaxInt);
    end;
  GEvLogPath := EvidenceName('_run.log');
  EvidenceNote('program   : ' + ExtractFileName(ParamStr(0)));
  EvidenceNote('started   : ' + FormatDateTime('yyyy-mm-dd hh:nn:ss', Now));
end;

function EvidenceForm: TForm;
begin
  // Application.MainForm is the normal case. The walkthrough suite builds its
  // form in code and never assigns MainForm, so fall back to the first form the
  // screen knows about - otherwise that one demo would leave no evidence.
  Result := nil;
  if Application = nil then
    Exit;
  if Application.MainForm <> nil then
    Result := Application.MainForm
  else if (Screen <> nil) and (Screen.FormCount > 0) then
    Result := Screen.Forms[0];
end;

procedure EvidenceFinish;
var
  bmp: TBitmap;
  png: TPortableNetworkGraphic;
  frm: TForm;
begin
  if GEvFinished then
    Exit;
  GEvFinished := True;
  EvidenceBegin;

  // 1. Screenshot first, while the window still exists and still holds the
  //    final state. GetFormImage is the widgetset-neutral replacement for the
  //    Win32 BitBlt the original used: it renders the client area exactly as
  //    the compositor shows it, so the bitmap is the demo edge to edge. The form
  //    is raised first because a covered window would otherwise capture its
  //    cover.
  frm := EvidenceForm;
  if frm <> nil then
    begin
      frm.BringToFront;
      frm.Update;
      Application.ProcessMessages;
      Sleep(150);
      bmp := frm.GetFormImage;
      try
        if (bmp <> nil) and (bmp.Width > 40) and (bmp.Height > 40) then
          begin
            png := TPortableNetworkGraphic.Create;
            try
              png.Assign(bmp);
              GEvShotPath := EvidenceName('_screen.png');
              png.SaveToFile(GEvShotPath);
            finally
              png.Free;
            end;
          end;
      finally
        bmp.Free;
      end;
    end;

  // 2. The log. A demo that owns its own log (the storage demos keep a richer
  //    one) already wrote everything it wants to say; only the screenshot is
  //    ours to add there.
  if GEvOwnLog then
    Exit;
  EvidenceNote('stopped   : ' + FormatDateTime('yyyy-mm-dd hh:nn:ss', Now));
  if GEvShotPath <> '' then
    EvidenceNote('screenshot: ' + ExtractFileName(GEvShotPath));
  // Close the streaming handle before the rewrite: the rewrite defines the final
  // file, and two writers on one log would leave it half written.
  EvidenceCloseRaw;
  if GEvLines <> nil then
    try
      GEvLines.SaveToFile(GEvLogPath);
    except
      // Same rule as everywhere else: logging must never raise.
    end;
end;

procedure TEvidenceTimer.HookedWindowProc(var Message: TLMessage);
begin
  // Close button, Alt+F4 and Application.Terminate all arrive here first; the
  // screenshot has to happen before the window is destroyed, not after.
  if (Message.Msg = CWM_CLOSE) and (GEvHookedForm <> nil) then
    EvidenceFinish;
  if Assigned(GEvOldWndProc) then
    GEvOldWndProc(Message);
end;

procedure TEvidenceTimer.HandleException(Sender: TObject; E: Exception);
begin
  EvidenceNote('EXCEPTION  ' + E.ClassName + ': ' + E.Message);
  EvidenceFlush;
end;

procedure TEvidenceTimer.Fire(Sender: TObject);
var
  frm: TForm;
begin
  // Application is only missing if the timer somehow fires before Forms is up;
  // keep the timer armed in that case instead of giving up on the first tick.
  if Application = nil then
    Exit;
  frm := EvidenceForm;
  if (frm <> nil) and (GEvHookedForm = nil) then
    begin
      GEvOldWndProc := frm.WindowProc;
      GEvHookedForm := frm;
      frm.WindowProc := HookedWindowProc;
    end;
  // Route unhandled exceptions into the run log too: the default handler only
  // opens a dialog, and a headless run never sees a dialog.
  if not Assigned(Application.OnException) then
    Application.OnException := HandleException;
  EvidenceBegin;
  Enabled := False;
end;


{ ------------------------------------------------------------- self drive }

/// Scripted run used by this port's verification pass.
///
/// Every demo must produce its own log and screenshot without a human clicking,
/// and the switch lives here instead of in each form: a hundred copies of the
/// same timer would drift apart, and the first one to drift would turn the
/// verification result into a lie.
///
///   <exe> -selftest [-click=btnStart;btnStop] [-hold=3000] [-step=100]
///
/// -click   clicks the named controls, in order, one per step, after the window
///          has painted. Names are resolved on the forms themselves, so the
///          names in the .lfm are the script - no separate list to forget.
/// -hold    milliseconds to stay open before the window closes itself. The
///          server half of a pair is started with a longer hold than the client,
///          so both ends are alive at the same time.
/// -step    milliseconds between two clicks (default 100, floor 50). Use it when
///          a step has to wait for a peer: a connect plus five round trips needs
///          more than one tenth of a second per row.
/// -set     fills inputs before the first click, as name=value;name=value. A demo
///          whose buttons act on a name or a password is untestable without it,
///          and typing by hand is exactly what a scripted run must not require.
type
  TSelfDrive = class(TTimer)
  private
    FSteps: TStringList;
    FSets: TStringList;
    FSetsApplied: Boolean;
    FHoldMs: Integer;
    FStepMs: Integer;
    FElapsed: Integer;
    FIndex: Integer;
    FClosed: Boolean;
    procedure ApplySets;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Tick(Sender: TObject);
  end;

var
  GSelfDrive: TSelfDrive = nil;

function HasParam(const ASwitch: string): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 1 to ParamCount do
    if SameText(ParamStr(i), ASwitch) then
      Exit(True);
end;

constructor TSelfDrive.Create(AOwner: TComponent);
var
  i: Integer;
  p: string;
  stepMs: Integer;
begin
  inherited Create(AOwner);
  FSteps := TStringList.Create;
  FSets := TStringList.Create;
  FSets.Delimiter := ';';
  FSets.StrictDelimiter := True;
  FSetsApplied := False;
  FHoldMs := 3000;
  // 100 ms between steps is right for a form that only talks to itself. A pair
  // demo needs the peer to answer before the next click, so -step= lets the
  // caller widen the gap instead of padding the script with empty names.
  stepMs := 100;
  for i := 1 to ParamCount do
    begin
      p := ParamStr(i);
      if Copy(p, 1, 7) = '-click=' then
        begin
          // Semicolon separated, so one switch can drive a whole sequence in the
          // order the demo expects instead of relying on timer coincidence.
          FSteps.Delimiter := ';';
          FSteps.StrictDelimiter := True;
          FSteps.DelimitedText := Copy(p, 8, MaxInt);
        end
      else if Copy(p, 1, 5) = '-set=' then
        FSets.DelimitedText := Copy(p, 6, MaxInt)
      else if Copy(p, 1, 6) = '-step=' then
        stepMs := StrToIntDef(Copy(p, 7, MaxInt), 100)
      else if Copy(p, 1, 6) = '-hold=' then
        FHoldMs := StrToIntDef(Copy(p, 7, MaxInt), 3000);
    end;
  if stepMs < 50 then
    stepMs := 50;
  FStepMs := stepMs;
  // The timer must stay fine grained: a coarse interval would both quantise the
  // click times and make the elapsed counter jump, so a step and the shutdown
  // could land in the same tick and the last click would never reach the log.
  Interval := 100;
  OnTimer := Tick;
end;

destructor TSelfDrive.Destroy;
begin
  FreeAndNil(FSteps);
  FreeAndNil(FSets);
  inherited Destroy;
end;

/// Fills the inputs named in -set, once, before the first click. The value is
/// everything after the first '=', so a value may itself contain '='.
procedure TSelfDrive.ApplySets;
var
  i, k: Integer;
  f: Integer;
  pair, aName, aValue: string;
  c: TComponent;
  frm: TForm;
begin
  for i := 0 to FSets.Count - 1 do
    begin
      pair := FSets[i];
      k := Pos('=', pair);
      if k <= 0 then
        Continue;
      aName := Trim(Copy(pair, 1, k - 1));
      aValue := Copy(pair, k + 1, MaxInt);
      if aName = '' then
        Continue;
      for f := 0 to Screen.FormCount - 1 do
        begin
          frm := Screen.Forms[f];
          c := frm.FindComponent(aName);
          if c is TEdit then
            TEdit(c).Text := aValue
          else if c is TMemo then
            TMemo(c).Text := aValue;
        end;
    end;
end;

procedure TSelfDrive.Tick(Sender: TObject);
var
  i: Integer;
  c: TComponent;
  frm: TForm;
  ctl: TControl;
  aName: string;
begin
  Inc(FElapsed, Interval);

  // Let the form finish its first paint: a click that lands during OnCreate
  // reads half-built state, and the run log would then describe a state nobody
  // ever saw on screen.
  if FElapsed < 400 then
    Exit;

  if not FSetsApplied then
    begin
      FSetsApplied := True;
      ApplySets;
    end;

  // -step is the gap between two clicks, so a pair demo can give the peer time
  // to answer without padding the script with empty entries. Clicks are released
  // as soon as their own slot has come, never batched.
  while (FIndex < FSteps.Count) and (FElapsed >= 400 + FIndex * FStepMs) do
    begin
      aName := Trim(FSteps[FIndex]);
      Inc(FIndex);
      if aName <> '' then
        for i := 0 to Screen.FormCount - 1 do
          begin
            frm := Screen.Forms[i];
            c := frm.FindComponent(aName);
            // TControl.Click is protected in LCL, so the scripted click calls
            // the handler itself. That is the same code the widget would run on
            // a real click; only the button's pressed animation is skipped.
            if c is TControl then
              begin
                ctl := TControl(c);
                if Assigned(ctl.OnClick) then
                  ctl.OnClick(ctl);
              end;
          end;
    end;

  // Hold counts from the end of the script, not from start-up, otherwise a long
  // step sequence would run past its own shutdown point.
  if (not FClosed) and (FElapsed >= 400 + FSteps.Count * FStepMs + FHoldMs) then
    begin
      FClosed := True;
      Enabled := False;
      // Evidence first: for the main form LCL turns Close into
      // Application.Terminate, which never sends WM_CLOSE to the hook, so a
      // scripted run that relied on the hook would leave no screenshot behind.
      EvidenceFinish;
      frm := EvidenceForm;
      if frm <> nil then
        frm.Close;
      Application.Terminate;
    end;
end;

{ ---- label metrics -------------------------------------------------------
  See the note next to the interface declaration. Only AutoSize labels are
  touched: fixed-size labels were laid out by hand and must keep their box. }
type
  TKitLabelFix = class
    procedure FormAdded(Sender: TObject; AForm: TCustomForm);
  end;

procedure FixLabelMetrics(AForm: TCustomForm);
var
  i: Integer;
  L: TLabel;
begin
  if AForm = nil then
    Exit;
  for i := 0 to AForm.ComponentCount - 1 do
    if AForm.Components[i] is TLabel then
      begin
        L := TLabel(AForm.Components[i]);
        if L.AutoSize then
          begin
            L.AutoSize := False;
            L.AutoSize := True;
          end;
      end;
end;

procedure TKitLabelFix.FormAdded(Sender: TObject; AForm: TCustomForm);
begin
  FixLabelMetrics(AForm);
end;

var
  GLabelFix: TKitLabelFix;

initialization
  // Every demo gets its captions re-measured, see FixLabelMetrics.
  GLabelFix := TKitLabelFix.Create;
  Screen.AddHandlerFormAdded(GLabelFix.FormAdded, True);
  { ---- layout self audit, see the comment above UiAuditStart --------------
    Every demo links this unit, so one env var turns the check on for all of
    them:
        set UI_AUDIT_LOG=<folder>
    Each exe then writes <exe name>_audit.txt with one line per offending
    control. Silent and free when the variable is absent. }
  if GetEnvironmentVariable('UI_AUDIT_LOG') <> '' then
    UiAuditStart;

  // Run log + exit screenshot, on for every demo without a line of form code.
  GEvTimer := TEvidenceTimer.Create(nil);

  // Scripted click run, only when asked for: a plain double click on the exe must
  // never start clicking itself.
  if HasParam('-selftest') then
    GSelfDrive := TSelfDrive.Create(nil);

finalization
  // The drive is freed first so no timer callback can fire into a form that is
  // already on its way out.
  GSelfDrive.Free;
  EvidenceFinish;
  // A run that never finished (no form, immediate halt) still has to release the
  // append handle, or the file stays locked while the next copy tries to open it.
  EvidenceCloseRaw;
  GEvTimer.Free;
  GKanTitle.Free;
  GKanItem.Free;
  GKanNote.Free;

end.
