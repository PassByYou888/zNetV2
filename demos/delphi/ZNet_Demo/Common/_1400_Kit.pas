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
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.SyncObjs, System.Types, System.UITypes, System.Math,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  // PNG writing for the exit screenshot; the RTL ships it, no third party.
  Vcl.Imaging.pngimage;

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

{ ------------------------------------------------------------- TLogPump }

constructor TLogPump.Create(AMemo: TMemo; ACapacity: Integer);
begin
  inherited Create;
  FMemo := AMemo;
  FMax := 4096;
  FCapacity := ACapacity;
  FStaging := TStringList.Create;
  FLock := TCriticalSection.Create;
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
  buf: TBytes;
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
          buf := TEncoding.UTF8.GetBytes(line + sLineBreak);
          if Length(buf) > 0 then
              fs.WriteBuffer(buf[0], Length(buf));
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
  Result.Font.Assign(UiFont(11, False, CFaceMono));
  Result.Color := TColor($00FCFCFC);
  // ssBoth, not ssVertical: with WordWrap off a long line would otherwise run
  // past the right edge and be cut with no way to read the rest of it.
  Result.ScrollBars := ssBoth;
  Result.WordWrap := False;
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

procedure LogLine(AMemo: TMemo; const AText: string; const AMaxLines: Integer);
var
  follow: Boolean;
  first, lineH, visible, total: Integer;
  i, keep: Integer;
  batch: TStringList;
  dc: HDC;
  tm: TTextMetric;
begin
  if AMemo = nil then
    Exit;
  // Follow the tail only when the viewer is already at the tail. A resize makes
  // the control jump back to line 0 and stop following, which reads as "the log
  // froze" in a demo whose whole point is that it keeps moving. When the viewer
  // has scrolled up on purpose, leave the caret alone.
  // TMemo offers no Canvas, so the line height is measured on its own DC with
  // its own font selected; a guessed constant would be off on a 150% display.
  total := AMemo.Lines.Count;
  first := AMemo.Perform(EM_GETFIRSTVISIBLELINE, 0, 0);
  lineH := 16;
  dc := GetDC(AMemo.Handle);
  if dc <> 0 then
    try
      SelectObject(dc, AMemo.Font.Handle);
      if GetTextMetrics(dc, tm) then
        lineH := tm.tmHeight + tm.tmExternalLeading;
    finally
      ReleaseDC(AMemo.Handle, dc);
    end;
  if lineH <= 0 then
    lineH := 16;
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
      AMemo.Perform(EM_SCROLLCARET, 0, 0);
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

function timeBeginPeriod(uPeriod: Cardinal): Cardinal; stdcall;
  external 'winmm.dll' name 'timeBeginPeriod';
function timeEndPeriod(uPeriod: Cardinal): Cardinal; stdcall;
  external 'winmm.dll' name 'timeEndPeriod';

procedure TightTimer(const AEnable: Boolean);
begin
  if AEnable then
    timeBeginPeriod(1)
  else
    timeEndPeriod(1);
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
  i: Integer;
begin
  for i := 0 to AParent.ControlCount - 1 do
    UiAuditOne(AParent.Controls[i], AParent, ALines);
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
        L.Add('FORM|' + Screen.Forms[i].Name + '|' +
          IntToStr(Screen.Forms[i].ClientWidth) + 'x' +
          IntToStr(Screen.Forms[i].ClientHeight));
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
  GEvLogPath: string = '';
  GEvShotPath: string = '';
  GEvOwnLog: Boolean = False;
  GEvFinished: Boolean = False;

  GEvTimer: TTimer = nil;

type
  /// Installs the evidence hook on the first idle tick.
  ///
  /// A timer, not the unit's initialization: this unit is initialised before
  /// Vcl.Forms has finished creating Application, and reading MainForm from
  /// initialization would dereference a half-built object.
  TEvidenceTimer = class(TTimer)
  public
    constructor Create(AOwner: TComponent); override;
    procedure Fire(Sender: TObject);
    /// Application.OnMessage handler. It has to be a method: the RTL hands
    /// OnMessage a method pointer, not a plain procedure.
    procedure MessageHook(var Msg: TMsg; var Handled: Boolean);
  end;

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
    Result := ExeSideFile('_run.log');
end;

procedure EvidenceOwnsLog;
begin
  GEvOwnLog := True;
end;

procedure EvidenceNote(const S: string);
begin
  if GEvOwnLog or (GEvLines = nil) or (GEvLock = nil) then
    Exit;
  GEvLock.Enter;
  try
    // A runaway demo must not fill the disk with its own log.
    if GEvLines.Count < 20000 then
      GEvLines.Add(FmtClock + '  ' + S);
  finally
    GEvLock.Leave;
  end;
end;

procedure EvidenceBegin;
begin
  if GEvLines <> nil then
    Exit;
  GEvLock := TCriticalSection.Create;
  GEvLines := TStringList.Create;
  GEvLogPath := ExeSideFile('_run.log');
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
  png: TPngImage;
  frm: TForm;
  w, h: Integer;
  dc: HDC;
  // THandle, not HWND: HWND as the type of a local failed to resolve here.
  wnd: THandle;
begin
  if GEvFinished then
    Exit;
  GEvFinished := True;
  EvidenceBegin;

  // 1. Screenshot first, while the window still exists and still holds the
  //    final state. BitBlt from the window DC is what the audience sees; the
  //    form is brought forward because a covered window would capture whatever
  //    covers it.
  frm := EvidenceForm;
  if frm <> nil then
    begin
      wnd := frm.Handle;
      // Client area, not the window frame: the caption is painted by the
      // compositor, so GetWindowDC leaves whatever was behind the title bar in
      // the bitmap. The client DC is exactly the demo, edge to edge.
      w := frm.ClientWidth;
      h := frm.ClientHeight;
      if (wnd <> 0) and (w > 40) and (h > 40) then
        begin
          SetForegroundWindow(wnd);
          frm.BringToFront;
          frm.Update;
          Sleep(150);
          bmp := TBitmap.Create;
          try
            bmp.PixelFormat := pf24bit;
            bmp.SetSize(w, h);
            dc := GetDC(wnd);
            try
              BitBlt(bmp.Canvas.Handle, 0, 0, w, h, dc, 0, 0, SRCCOPY);
            finally
              ReleaseDC(wnd, dc);
            end;
            png := TPngImage.Create;
            try
              png.Assign(bmp);
              GEvShotPath := ExeSideFile('_screen.png');
              png.SaveToFile(GEvShotPath);
            finally
              png.Free;
            end;
          finally
            bmp.Free;
          end;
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
  if GEvLines <> nil then
    GEvLines.SaveToFile(GEvLogPath);
end;

procedure TEvidenceTimer.MessageHook(var Msg: TMsg; var Handled: Boolean);
var
  frm: TForm;
begin
  // Close button, Alt+F4 and Application.Terminate all arrive here first; the
  // screenshot has to happen before the window is destroyed, not after.
  if Msg.message <> WM_CLOSE then
    Exit;
  frm := EvidenceForm;
  if (frm <> nil) and (Msg.hwnd = frm.Handle) then
    EvidenceFinish;
end;

procedure TEvidenceTimer.Fire(Sender: TObject);
begin
  // Application is only missing if the timer somehow fires before Vcl.Forms is
  // up; keep the timer armed in that case instead of giving up on the first tick.
  if Application = nil then
    Exit;
  if not Assigned(Application.OnMessage) then
    Application.OnMessage := MessageHook;
  EvidenceBegin;
  Enabled := False;
end;


initialization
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

finalization
  EvidenceFinish;
  GEvTimer.Free;
  GKanTitle.Free;
  GKanItem.Free;
  GKanNote.Free;

end.
