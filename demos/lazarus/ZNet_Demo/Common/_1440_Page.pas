unit _1440_Page;

{ 1440 - the page shell used by the whole "ops bus" family.

  Five pairs share one look: a title strip, a stack of cards, a status bar and a
  log card. Repeating that layout by hand in ten forms is how the family drifts
  apart, so the geometry lives here once and every form only says which cards it
  wants and in what order.

  A card added with height 0 is the grow card: it takes whatever vertical space
  is left after the fixed cards. Everything is relaid on resize, and the body
  strip of each card is re-fitted, which is the step that keeps a widened card
  from clipping the controls that were placed at design width. }

{ Delphi syntax: the source project compiled with the Delphi mode switch. }
{$mode delphi}{$H+}
interface

uses
  SysUtils, Classes, Generics.Collections, Types, Math,
  LCLType, SyncObjs,
  Graphics, Controls, Forms, StdCtrls, ExtCtrls,
  _1400_Kit;

type
{ A plain alias keeps the generic parameter readable: FPC cannot parse the nested
  form TList<TArray<Double>> in Delphi mode, and the alias is the canonical workaround. }
  TDoubles = TArray<Double>;


  /// A row of big numbers under small captions, laid out evenly across the card
  /// body. The shell keeps every row it handed out and relayouts them when the
  /// window changes width, so a form never recomputes these positions itself.
  TStatRow = class
  private
    FHost: TPanel;
    FCaps: TList<TLabel>;
    FVals: TList<TLabel>;
    FTop: Integer;
    FHeight: Integer;
  public
    constructor Create(AHost: TPanel; ATop, AHeight: Integer);
    destructor Destroy; override;
    /// Returns the value label so the form can keep writing numbers into it.
    { * ACaption_Size exists because the caption is body text too: a demo whose
        owner demands a 12 pt minimum can raise it without touching the shared
        visual rhythm (the default stays 10 pt). }
    function Add(const ACaption: string; ACaption_Size: Integer = 10): TLabel;
    procedure Layout;
    /// Value label of the n-th column, nil when out of range.
    function Value(const AIndex: Integer): TLabel;
    property Top: Integer read FTop write FTop;
    property Height: Integer read FHeight write FHeight;
  end;

  TPageShell = class
  private
    FForm: TForm;
    FHeader: TPanel;
    FStatus: TPanel;
    FTitle: TLabel;
    FSub: TLabel;
    FBadge: TLabel;
    FLeft: TLabel;
    FRight: TLabel;
    FCards: TList<TCard>;
    FHeights: TList<Integer>;
    FRows: TList<TStatRow>;
    FOwners: TList<TPanel>;
    FLogCard: TCard;
    FLogMemo: TMemo;
    FLogPump: TLogPump;
    FScroll: TScrollBox;
    FInLayout: Boolean;
    procedure DoLayout;
    procedure ScrollResized(Sender: TObject);
  public
    constructor Create(AForm: TForm; const ATitle, ASub: string);
    destructor Destroy; override;
    /// AHeight 0 means "take the rest of the page".
    function AddCard(const ATitle: string; AHeight: Integer;
      const AAccent: TColor = clAccent): TCard;
    { * AFont_Size is the mono log size; 10 pt is the family default, and a demo
        that must show 12 pt body text can raise it per instance. }
    procedure AddLog(const AHeight: Integer = 150; AFont_Size: Integer = 10);
    function AddStatRow(const ACard: TCard; ATop, AHeight: Integer): TStatRow;
  /// Re-measures every stat row. Column widths follow the digits they hold, so
  /// a value that grows from "0" to "568119" has to trigger a re-measure;
  /// waiting for the next window resize leaves the number overlapping its
  /// neighbour, which is exactly what the first measured-width attempt did.
  procedure Fit_Rows;
    /// Called by the form's FormResize.
    procedure Layout;
    /// Marks the grow card dirty so it repaints on the next idle.
    procedure Repaint;
    property LogMemo: TMemo read FLogMemo;
    property LogPump: TLogPump read FLogPump;
    property Header: TPanel read FHeader;
    property Status: TPanel read FStatus;
    property Badge: TLabel read FBadge;
    property StatusLeft: TLabel read FLeft;
    property StatusRight: TLabel read FRight;
    property Cards: TList<TCard> read FCards;
  end;

/// A connection lamp plus its one-line sentence, shared by both sides.
procedure PaintLamp(const ALamp: TShape; const AText: TLabel; AColor: TColor;
  const ACaption: string);

type
  /// Stacked spark bands: one caption, one current value and one normalised
  /// line per band. Both halves of a pair draw their data through this, so the
  /// server's own reading and the client's echo of it are the same picture.
  TBandChart = class
  private
    FPanel: TPaintBox;
    FTitles: TList<string>;
    FBands: TList<TDoubles>;
    FColors: TList<TColor>;
    FTints: TList<TColor>;
    FEmpty: string;
    procedure PaintPanel(Sender: TObject);
  public
    constructor Create(AParent: TWinControl; const AEmpty: string);
    /// Bind to a paint box that the form declares in its .dfm, so the chart's
    /// bounds and anchors are design-time data instead of code.
    constructor CreateOn(APanel: TPaintBox; const AEmpty: string);
    destructor Destroy; override;
    function AddBand(const ATitle: string; AColor, ATint: TColor): Integer;
    procedure SetBand(const AIndex: Integer; const AValues: TArray<Double>);
    procedure Clear;
    procedure Repaint;
    property Panel: TPaintBox read FPanel;
  end;

  /// A fixed-row list on a paint box. The form hands over the rows it wants and
  /// this keeps the drawing, the empty sentence and the row rhythm in one place.
  TRowList = class
  private
    FBox: TPaintBox;
    FRows: TArray<TRowItem>;
    FEmpty: string;
    FRowH: Integer;
    procedure Paint(Sender: TObject);
  public
    constructor Create(AParent: TWinControl; const AEmpty: string; const ARowH: Integer = 26);
    /// Bind the list to a paint box declared in the form's .dfm. Same behaviour
    /// as Create, except the box already exists and keeps its designed bounds.
    constructor CreateOn(ABox: TPaintBox; const AEmpty: string; const ARowH: Integer = 26);
    procedure SetRows(const ARows: TArray<TRowItem>);
    procedure Clear;
    procedure Repaint;
    /// The line drawn while the list is empty. A page that once said "log in
    /// first" has to be able to say "this folder is empty" once it did.
    procedure SetEmptyHint(const S: string);
    property Box: TPaintBox read FBox;
    property RowHeight: Integer read FRowH write FRowH;
  end;

implementation

const
  /// Width every page in the 1400 family was laid out for.
  CDesignWidth = 1120;
  /// Room reserved for the vertical scroll bar so the design width still fits.
  CScrollBarGutter = 18;

{ ------------------------------------------------------------- TStatRow }

constructor TStatRow.Create(AHost: TPanel; ATop, AHeight: Integer);
begin
  inherited Create;
  FHost := AHost;
  FTop := ATop;
  FHeight := AHeight;
  FCaps := TList<TLabel>.Create;
  FVals := TList<TLabel>.Create;
end;

destructor TStatRow.Destroy;
begin
  FCaps.Free;
  FVals.Free;
  inherited Destroy;
end;

function TStatRow.Add(const ACaption: string; ACaption_Size: Integer): TLabel;
var
  cap: TLabel;
begin
  cap := NewLabel(FHost.Owner, FHost, ACaption, ACaption_Size, clInkFaint);
  Result := NewLabel(FHost.Owner, FHost, '—', 26, clInk, True);
  FCaps.Add(cap);
  FVals.Add(Result);
end;

function TStatRow.Value(const AIndex: Integer): TLabel;
begin
  if (AIndex >= 0) and (AIndex < FVals.Count) then
    Result := FVals[AIndex]
  else
    Result := nil;
end;

{ Columns are as wide as their own content needs, then the surplus is shared
  equally. An even split looked fine while every value was short, but a value
  like 568119 at 26 pt is wider than one fifth of a 1040-wide card, so it ran
  into its neighbour and printed "568119 65536" as one unreadable blob. }
procedure TStatRow.Layout;
var
  i, n, x, avail, need, total, extra, tw, minw: Integer;
  widths: array of Integer;
  bmp: TBitmap;
begin
  n := FVals.Count;
  if n = 0 then
    Exit;
  // Left/right insets match the card body rhythm used everywhere in the family.
  avail := FHost.ClientWidth - 20 - 16;
  if avail < 60 then
    Exit;

  SetLength(widths, n);
  total := 0;
  bmp := TBitmap.Create;
  try
    for i := 0 to n - 1 do
      begin
        bmp.Canvas.Font.Assign(FVals[i].Font);
        need := bmp.Canvas.TextWidth(FVals[i].Caption) + 14;
        bmp.Canvas.Font.Assign(FCaps[i].Font);
        tw := bmp.Canvas.TextWidth(FCaps[i].Caption) + 8;
        if tw > need then
          need := tw;
        widths[i] := need;
        Inc(total, need);
      end;
  finally
    bmp.Free;
  end;

  if total >= avail then
    begin
      // Proportional squeeze: a value may clip on the right, but two numbers
      // never land on top of each other.
      for i := 0 to n - 1 do
        widths[i] := Integer((Int64(widths[i]) * avail) div total);
    end
  else
    begin
      extra := (avail - total) div n;
      for i := 0 to n - 1 do
        Inc(widths[i], extra);
    end;

  x := 20;
  for i := 0 to n - 1 do
    begin
      minw := widths[i] - 6;
      if minw < 24 then
        minw := 24;
      FCaps[i].Left := x;
      FCaps[i].Top := FTop;
      FCaps[i].Width := minw;
      FVals[i].Left := x - 2;
      FVals[i].Top := FTop + 16;
      FVals[i].Width := minw;
      Inc(x, widths[i]);
    end;
end;

{ ------------------------------------------------------------ TPageShell }

constructor TPageShell.Create(AForm: TForm; const ATitle, ASub: string);
var
  W: Integer;
begin
  inherited Create;
  FForm := AForm;
  FCards := TList<TCard>.Create;
  FHeights := TList<Integer>.Create;
  FRows := TList<TStatRow>.Create;
  FOwners := TList<TPanel>.Create;

  FForm.Color := clPageBg;
  FForm.Font.Assign(UiFont(11));
  FForm.DoubleBuffered := True;

  FHeader := NewPanel(FForm, FForm, alTop, clCardBg);
  FHeader.Height := 92;
  FHeader.BevelOuter := bvNone;

  FTitle := NewLabel(FForm, FHeader, ATitle, 22, clInk, True);
  FTitle.Left := 24;
  FTitle.Top := 14;

  FSub := NewLabel(FForm, FHeader, ASub, 11, clInkSoft);
  FSub.Left := 24;
  FSub.Top := 52;

  FBadge := NewLabel(FForm, FHeader, '未连接', 11, clInkSoft);
  FBadge.Alignment := taRightJustify;
  FBadge.Top := 20;
  FBadge.Width := 260;
  FBadge.Left := FForm.ClientWidth - 24 - FBadge.Width;

  FStatus := NewPanel(FForm, FForm, alBottom, clPanelTint);
  FStatus.Height := 34;
  FStatus.BevelOuter := bvNone;

  FLeft := NewLabel(FForm, FStatus, '', 10, clInkSoft);
  FLeft.Left := 16;
  FLeft.Top := 9;

  FRight := NewLabel(FForm, FStatus, '', 10, clInkSoft);
  FRight.Alignment := taRightJustify;
  FRight.Top := 9;
  FRight.Width := 240;

  { Everything between the header and the status bar scrolls. A page is taller
    than a small window far more often than it is wider, and a scroll box keeps
    every card at the height its own layout was designed for while still letting
    the whole thing be reached. }
  FScroll := TScrollBox.Create(FForm);
  FScroll.Parent := FForm;
  FScroll.Align := alClient;
  FScroll.BorderStyle := bsNone;
  FScroll.Color := clPageBg;
  FScroll.DoubleBuffered := True;
  FScroll.AutoScroll := True;
  FScroll.HorzScrollBar.Visible := False;
  FScroll.VertScrollBar.Smooth := True;
  FScroll.VertScrollBar.Tracking := True;
  FScroll.OnResize := ScrollResized;

  FLogPump := nil;
  FLogMemo := nil;

  { Rows use x coordinates measured for the 1120 px design width, so the usable
    width must never drop below it. The scroll box may take 17 px for its
    vertical bar, hence the extra gutter; without it every right-aligned button
    in the family drifts past the card edge as soon as a page scrolls. }
  if FForm.ClientWidth < CDesignWidth + CScrollBarGutter then
    FForm.ClientWidth := CDesignWidth + CScrollBarGutter;
  W := FForm.Width - FForm.ClientWidth;
  if FForm.Constraints.MinWidth < FForm.ClientWidth + W then
    FForm.Constraints.MinWidth := FForm.ClientWidth + W;
end;

destructor TPageShell.Destroy;
begin
  FLogPump.Free;
  FRows.Free;
  FOwners.Free;
  FHeights.Free;
  FCards.Free;
  inherited Destroy;
end;

function TPageShell.AddCard(const ATitle: string; AHeight: Integer;
  const AAccent: TColor): TCard;
begin
  Result := NewCard(FForm, FForm, ATitle, Max(AHeight, 80), AAccent);
  { Cards are docked nowhere: the shell positions them, but they must live in the
    scroll box so a tall page can be reached in a short window. }
  Result.Box.Parent := FScroll;
  Result.Box.Align := alNone;
  FCards.Add(Result);
  FHeights.Add(AHeight);
end;

procedure TPageShell.AddLog(const AHeight: Integer; AFont_Size: Integer);
begin
  FLogCard := AddCard('日志', AHeight, clIdle);
  FLogMemo := NewMemo(FForm, FLogCard.Body);
  FLogMemo.Left := 0;
  FLogMemo.Top := 0;
  FLogMemo.Width := FLogCard.Body.ClientWidth;
  FLogMemo.Height := FLogCard.Body.ClientHeight;
  FLogMemo.BorderStyle := bsNone;
  FLogMemo.Font.Assign(UiFont(AFont_Size, False, CFaceMono));
  FLogMemo.Color := clCardBg;
  FLogMemo.ScrollBars := ssVertical;
  FLogMemo.WordWrap := True;
  FLogPump := TLogPump.Create(FLogMemo);
  FOwners.Add(FLogCard.Body);
end;

function TPageShell.AddStatRow(const ACard: TCard; ATop, AHeight: Integer): TStatRow;
begin
  Result := TStatRow.Create(ACard.Body, ATop, AHeight);
  FRows.Add(Result);
  FOwners.Add(ACard.Body);
end;

{ Layout trace, off unless the ZUI_LOG environment variable names a file. It is
  how a resize that ends up with a card on top of the status bar gets explained:
  every pass prints the client size it saw and the height it handed each card. }
procedure UiTrace(const S: string);
var
  Path: string;
  L: TStringList;
begin
  Path := GetEnvironmentVariable('ZUI_LOG');
  if Path = '' then
    Exit;
  L := TStringList.Create;
  try
    if FileExists(Path) then
      L.LoadFromFile(Path);
    L.Add(S);
    L.SaveToFile(Path);
  finally
    L.Free;
  end;
end;

procedure TPageShell.DoLayout;
const
  // A card may not be thinner than its title strip plus one line of body text.
  CCardFloor = 84;
  // The grow card is the log in practice; it keeps at least this much room.
  CGrowFloor = 96;
var
  i, y, gap, fixedH, growIdx, room, growH: Integer;
  declared: array of Integer;
  body: TPanel;
begin
  { Widening a card can make the scroll bar disappear, which changes the scroll
    client width and asks for another pass. The guard stops that ping-pong at
    one extra pass instead of an endless resize loop. }
  if FInLayout then
    Exit;
  FInLayout := True;
  gap := 12;
  FBadge.Left := FForm.ClientWidth - 24 - FBadge.Width;
  FRight.Left := FForm.ClientWidth - 16 - FRight.Width;

  growIdx := -1;
  fixedH := 0;
  SetLength(declared, FCards.Count);
  for i := 0 to FHeights.Count - 1 do
    begin
      declared[i] := Max(FHeights[i], CCardFloor);
      if FHeights[i] = 0 then
        growIdx := i
      else
        Inc(fixedH, declared[i]);
    end;

  room := FScroll.ClientHeight - 16 - (FCards.Count - 1) * gap;

  if growIdx >= 0 then
    growH := Max(room - fixedH, CGrowFloor)
  else
    growH := 0;

  { The cards live inside a scroll box, so a page taller than the screen is
    reachable instead of clipped, and the window never has to grow past the
    desktop to stay honest. Cards keep the heights their own layouts were built
    for - squeezing them made inner controls collide (a hint pinned to the card
    bottom landed on an edit pinned to the top), which is what a scroll box
    avoids entirely. The one card that may shrink is the grow card, because it
    holds a single alClient memo. }
  UiTrace(Format('layout client=%dx%d scroll=%dx%d fixed=%d grow=%d room=%d cards=%d',
    [FForm.ClientWidth, FForm.ClientHeight, FScroll.ClientWidth, FScroll.ClientHeight,
     fixedH, growH, room, FCards.Count]));

  y := 8;
  for i := 0 to FCards.Count - 1 do
    begin
      body := FCards[i].Box;
      body.Left := 12;
      body.Width := FScroll.ClientWidth - 24;
      body.Top := y;
      if i = growIdx then
        body.Height := growH
      else
        body.Height := declared[i];
      Inc(y, body.Height + gap);
    end;

  for i := 0 to FCards.Count - 1 do
    begin
      FitCardBody(FCards[i]);
      if (FLogCard.Body = FCards[i].Body) and (FLogMemo <> nil) then
        begin
          FLogMemo.Width := FCards[i].Body.ClientWidth;
          FLogMemo.Height := FCards[i].Body.ClientHeight;
        end;
    end;

  for i := 0 to FRows.Count - 1 do
    FRows[i].Layout;

  if FForm <> nil then
    FForm.Invalidate;
  FInLayout := False;
end;

{ The scroll box changes size on its own when a bar appears or disappears, and
  that is a real layout event: the cards have to be re-fitted to the new client
  width. }
procedure TPageShell.ScrollResized(Sender: TObject);
begin
  DoLayout;
end;

procedure TPageShell.Layout;
begin
  DoLayout;
end;

procedure TPageShell.Fit_Rows;
var
  i: Integer;
begin
  for i := 0 to FRows.Count - 1 do
    FRows[i].Layout;
end;

procedure TPageShell.Repaint;
begin
  if FForm <> nil then
    FForm.Invalidate;
end;

procedure PaintLamp(const ALamp: TShape; const AText: TLabel; AColor: TColor;
  const ACaption: string);
begin
  if ALamp <> nil then
    begin
      ALamp.Brush.Color := AColor;
      ALamp.Pen.Color := AColor;
    end;
  if AText <> nil then
    begin
      AText.Caption := ACaption;
      AText.Font.Color := AColor;
    end;
end;

{ ------------------------------------------------------------ TBandChart }

constructor TBandChart.Create(AParent: TWinControl; const AEmpty: string);
begin
  inherited Create;
  FEmpty := AEmpty;
  FTitles := TList<string>.Create;
  FBands := TList<TDoubles>.Create;
  FColors := TList<TColor>.Create;
  FTints := TList<TColor>.Create;
  FPanel := TPaintBox.Create(AParent.Owner);
  FPanel.Parent := AParent;
  FPanel.OnPaint := PaintPanel;
end;

constructor TBandChart.CreateOn(APanel: TPaintBox; const AEmpty: string);
begin
  inherited Create;
  FEmpty := AEmpty;
  FTitles := TList<string>.Create;
  FBands := TList<TDoubles>.Create;
  FColors := TList<TColor>.Create;
  FTints := TList<TColor>.Create;
  FPanel := APanel;
  FPanel.OnPaint := PaintPanel;
end;

destructor TBandChart.Destroy;
begin
  FTitles.Free;
  FBands.Free;
  FColors.Free;
  FTints.Free;
  inherited Destroy;
end;

function TBandChart.AddBand(const ATitle: string; AColor, ATint: TColor): Integer;
var
  empty: TArray<Double>;
begin
  FTitles.Add(ATitle);
  FBands.Add(empty);
  FColors.Add(AColor);
  FTints.Add(ATint);
  Result := FTitles.Count - 1;
end;

procedure TBandChart.SetBand(const AIndex: Integer; const AValues: TArray<Double>);
begin
  if (AIndex >= 0) and (AIndex < FBands.Count) then
    FBands[AIndex] := AValues;
end;

procedure TBandChart.Clear;
var
  i: Integer;
  empty: TArray<Double>;
begin
  for i := 0 to FBands.Count - 1 do
    FBands[i] := empty;
  Repaint;
end;

procedure TBandChart.Repaint;
begin
  if FPanel <> nil then
    FPanel.Invalidate;
end;

procedure TBandChart.PaintPanel(Sender: TObject);
var
  i, j, bandH, top, gap: Integer;
  r: TRect;
  vals, tmp: TArray<Double>;
  s: string;
begin
  with FPanel.Canvas do
    begin
      Brush.Color := clCardBg;
      FillRect(FPanel.ClientRect);
    end;

  if (FBands.Count = 0) or (Length(FBands[0]) = 0) then
    begin
      FPanel.Canvas.Font.Assign(UiFont(11));
      FPanel.Canvas.Font.Color := clInkFaint;
      FPanel.Canvas.TextOut(12, 12, FEmpty);
      Exit;
    end;

  gap := 12;
  bandH := (FPanel.ClientHeight - gap * (FBands.Count + 1)) div FBands.Count;
  if bandH < 40 then
    bandH := 40;

  for i := 0 to FBands.Count - 1 do
    begin
      top := gap + i * (bandH + gap);
      tmp := FBands[i];
      SetLength(vals, Length(tmp));
      for j := 0 to High(tmp) do
        vals[j] := tmp[j];

      if Length(vals) = 0 then
        Continue;

      FPanel.Canvas.Font.Assign(UiFont(10, True));
      FPanel.Canvas.Font.Color := FColors[i];
      FPanel.Canvas.TextOut(2, top - 1, FTitles[i]);

      FPanel.Canvas.Font.Assign(UiFont(11, True));
      FPanel.Canvas.Font.Color := clInk;
      s := FormatFloat('0.0', vals[High(vals)]);
      FPanel.Canvas.TextOut(2 + FPanel.Canvas.TextWidth(FTitles[i]) + 10, top - 2, s);

      FPanel.Canvas.Font.Assign(UiFont(9));
      FPanel.Canvas.Font.Color := clInkFaint;
      s := Format('窗口 %d 点', [Length(vals)]);
      FPanel.Canvas.TextOut(FPanel.ClientWidth - FPanel.Canvas.TextWidth(s) - 2, top, s);

      r := Rect(0, top + 18, FPanel.ClientWidth - 2, top + bandH);
      DrawSpark(FPanel.Canvas, r, vals, FTints[i], clCardBg);

      FPanel.Canvas.Pen.Color := clStroke;
      FPanel.Canvas.MoveTo(0, top + bandH + 3);
      FPanel.Canvas.LineTo(FPanel.ClientWidth - 2, top + bandH + 3);
    end;
end;

{ -------------------------------------------------------------- TRowList }

constructor TRowList.Create(AParent: TWinControl; const AEmpty: string; const ARowH: Integer);
begin
  inherited Create;
  FEmpty := AEmpty;
  FRowH := ARowH;
  FBox := TPaintBox.Create(AParent.Owner);
  FBox.Parent := AParent;
  { Without a size the paint box keeps its default ~100 px width and every row
    is clipped after the first word - the card looks empty for no reason.

    It must NOT be alClient: a card that owns a top row of edits and buttons
    calls SetBounds(0, 48, ...) to start the list under that row, and alClient
    silently overrides it on the next alignment pass, so the list paints over
    the edit boxes (1475 showed exactly that: the empty sentence sat on top of
    the "delete by name" field). Anchoring all four sides keeps the alClient
    behaviour - the list follows its parent - while letting the caller decide
    where the list starts. }
  FBox.Align := alNone;
  FBox.Anchors := [akLeft, akTop, akRight, akBottom];
  FBox.SetBounds(0, 0, AParent.ClientWidth, AParent.ClientHeight);
  FBox.OnPaint := Paint;
end;

constructor TRowList.CreateOn(ABox: TPaintBox; const AEmpty: string; const ARowH: Integer);
begin
  inherited Create;
  FEmpty := AEmpty;
  FRowH := ARowH;
  FBox := ABox;
  FBox.OnPaint := Paint;
end;

procedure TRowList.Paint(Sender: TObject);
begin
  DrawRows(FBox.Canvas, FBox.ClientRect, FRows, FRowH, 8, FEmpty);
end;

procedure TRowList.SetRows(const ARows: TArray<TRowItem>);
begin
  FRows := ARows;
  Repaint;
end;

procedure TRowList.Clear;
var
  empty: TArray<TRowItem>;
begin
  FRows := empty;
  Repaint;
end;

procedure TRowList.Repaint;
begin
  if FBox <> nil then
    FBox.Invalidate;
end;

procedure TRowList.SetEmptyHint(const S: string);
begin
  if FEmpty = S then
      Exit;
  FEmpty := S;
  Repaint;
end;

end.
