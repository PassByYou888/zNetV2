object FormLeakBoard: TFormLeakBoard
  Left = 0
  Top = 0
  Caption = 'CrossSocket 1158 - Cross platform leak board'
  ClientHeight = 820
  ClientWidth = 1280
  Color = 16316149
  Constraints.MinHeight = 700
  Constraints.MinWidth = 1180
  DoubleBuffered = True
  Font.Charset = DEFAULT_CHARSET
  Font.Color = 2105376
  Font.Height = -16
  Font.Name = 'Microsoft YaHei UI'
  Font.Style = []
  Position = poScreenCenter
  Scaled = False
  OnClose = FormClose
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  OnShow = FormShow
  TextHeight = 21
  object pnlLog: TPanel
    Left = 0
    Top = 630
    Width = 1280
    Height = 190
    Align = alBottom
    BevelOuter = bvNone
    Color = clWhite
    ParentBackground = False
    TabOrder = 3
    object lblLogCap: TLabel
      Left = 0
      Top = 0
      Width = 1280
      Height = 28
      Align = alTop
      Caption = '   Verdict'
      Font.Style = [fsBold]
      ParentFont = False
      Layout = tlCenter
    end
    object mmoLog: TMemo
      Left = 0
      Top = 28
      Width = 1280
      Height = 162
      Align = alClient
      BorderStyle = bsNone
      Color = 16579836
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -16
      Font.Name = 'Consolas'
      Font.Style = []
      ParentFont = False
      ReadOnly = True
      ScrollBars = ssBoth
      TabOrder = 0
      WordWrap = False
    end
  end
  object pnlHead: TPanel
    Left = 0
    Top = 0
    Width = 1280
    Height = 92
    Align = alTop
    BevelOuter = bvNone
    Color = clWhite
    ParentBackground = False
    TabOrder = 0
    object lblTitle: TLabel
      Left = 20
      Top = 8
      Width = 1240
      Height = 30
      AutoSize = False
      Caption = 'CrossSocket 1158 - Cross platform leak board'
      EllipsisPosition = epEndEllipsis
      Font.Height = -27
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object lblSubtitle: TLabel
      Left = 20
      Top = 44
      Width = 1240
      Height = 20
      AutoSize = False
      Caption = 
        'Reads the leaklab logs of Windows / Linux / FreeBSD / macOS: handle ' +
        'delta must stay at 0, a rising heap slope means a per-connection leak.'
      EllipsisPosition = epEndEllipsis
      Font.Color = 6316128
      ParentFont = False
    end
    object lblHint: TLabel
      Left = 20
      Top = 64
      Width = 1240
      Height = 20
      AutoSize = False
      Caption = 
        'Path: drop the logs next to the .exe -> Reload -> switch Handle / He' +
        'ap / RSS -> read the verdict, press Export snapshot to keep it.'
      EllipsisPosition = epEndEllipsis
      Font.Color = 8421504
      ParentFont = False
    end
  end
  object pnlParams: TPanel
    Left = 0
    Top = 92
    Width = 1280
    Height = 58
    Align = alTop
    BevelOuter = bvNone
    Color = 15921133
    ParentBackground = False
    TabOrder = 1
    object lblSrc: TLabel
      Left = 20
      Top = 14
      Width = 420
      Height = 28
      AutoSize = False
      Caption = 'Input folder'
      EllipsisPosition = epPathEllipsis
      Font.Color = 6316128
      ParentFont = False
    end
    object lblState: TLabel
      Left = 1050
      Top = 19
      Width = 210
      Height = 20
      AutoSize = False
      Caption = 'Idle'
      EllipsisPosition = epEndEllipsis
      Font.Style = [fsBold]
      ParentFont = False
    end
    object btnReload: TButton
      Left = 448
      Top = 10
      Width = 104
      Height = 36
      Caption = 'Reload'
      Font.Style = [fsBold]
      ParentFont = False
      TabOrder = 0
      OnClick = btnReloadClick
    end
    object btnFd: TButton
      Left = 562
      Top = 10
      Width = 108
      Height = 36
      Caption = 'Handle delta'
      TabOrder = 1
      OnClick = btnMetricClick
    end
    object btnHeap: TButton
      Left = 678
      Top = 10
      Width = 100
      Height = 36
      Caption = 'Heap delta'
      TabOrder = 2
      OnClick = btnMetricClick
    end
    object btnRss: TButton
      Left = 786
      Top = 10
      Width = 96
      Height = 36
      Caption = 'RSS delta'
      TabOrder = 3
      OnClick = btnMetricClick
    end
    object btnExport: TButton
      Left = 890
      Top = 10
      Width = 148
      Height = 36
      Caption = 'Export snapshot'
      TabOrder = 4
      OnClick = btnExportClick
    end
  end
  object grdStats: TGridPanel
    Left = 0
    Top = 150
    Width = 1280
    Height = 96
    Align = alTop
    BevelOuter = bvNone
    Color = clWhite
    ColumnCollection = <
      item
        Value = 16.666666666666660000
      end
      item
        Value = 16.666666666666660000
      end
      item
        Value = 16.666666666666660000
      end
      item
        Value = 16.666666666666660000
      end
      item
        Value = 16.666666666666660000
      end
      item
        Value = 16.666666666666660000
      end>
    ControlCollection = <
      item
        Column = 0
        Control = pnlCell1
        Row = 0
      end
      item
        Column = 1
        Control = pnlCell2
        Row = 0
      end
      item
        Column = 2
        Control = pnlCell3
        Row = 0
      end
      item
        Column = 3
        Control = pnlCell4
        Row = 0
      end
      item
        Column = 4
        Control = pnlCell5
        Row = 0
      end
      item
        Column = 5
        Control = pnlCell6
        Row = 0
      end>
    ParentBackground = False
    RowCollection = <
      item
        Value = 100.000000000000000000
      end>
    TabOrder = 2
    object pnlCell1: TPanel
      Left = 1
      Top = 1
      Width = 212
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 0
      object lblCap1: TLabel
        Left = 16
        Top = 12
        Width = 180
        Height = 20
        AutoSize = False
        Caption = 'Log files'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal1: TLabel
        Left = 16
        Top = 38
        Width = 180
        Height = 32
        AutoSize = False
        Caption = '0'
        EllipsisPosition = epEndEllipsis
        Font.Height = -27
        Font.Style = [fsBold]
        ParentFont = False
      end
    end
    object pnlCell2: TPanel
      Left = 214
      Top = 1
      Width = 212
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 1
      object lblCap2: TLabel
        Left = 16
        Top = 12
        Width = 180
        Height = 20
        AutoSize = False
        Caption = 'Cycles read'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal2: TLabel
        Left = 16
        Top = 38
        Width = 180
        Height = 32
        AutoSize = False
        Caption = '0'
        EllipsisPosition = epEndEllipsis
        Font.Height = -27
        Font.Style = [fsBold]
        ParentFont = False
      end
    end
    object pnlCell3: TPanel
      Left = 427
      Top = 1
      Width = 212
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 2
      object lblCap3: TLabel
        Left = 16
        Top = 12
        Width = 180
        Height = 20
        AutoSize = False
        Caption = 'Max handle delta'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal3: TLabel
        Left = 16
        Top = 38
        Width = 180
        Height = 32
        AutoSize = False
        Caption = '0'
        EllipsisPosition = epEndEllipsis
        Font.Height = -27
        Font.Style = [fsBold]
        ParentFont = False
      end
    end
    object pnlCell4: TPanel
      Left = 640
      Top = 1
      Width = 212
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 3
      object lblCap4: TLabel
        Left = 16
        Top = 12
        Width = 180
        Height = 20
        AutoSize = False
        Caption = 'Max heap delta KB'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal4: TLabel
        Left = 16
        Top = 38
        Width = 180
        Height = 32
        AutoSize = False
        Caption = '0'
        EllipsisPosition = epEndEllipsis
        Font.Height = -27
        Font.Style = [fsBold]
        ParentFont = False
      end
    end
    object pnlCell5: TPanel
      Left = 853
      Top = 1
      Width = 212
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 4
      object lblCap5: TLabel
        Left = 16
        Top = 12
        Width = 180
        Height = 20
        AutoSize = False
        Caption = 'Max RSS delta KB'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal5: TLabel
        Left = 16
        Top = 38
        Width = 180
        Height = 32
        AutoSize = False
        Caption = '0'
        EllipsisPosition = epEndEllipsis
        Font.Height = -27
        Font.Style = [fsBold]
        ParentFont = False
      end
    end
    object pnlCell6: TPanel
      Left = 1066
      Top = 1
      Width = 213
      Height = 94
      Align = alClient
      BevelOuter = bvNone
      Color = clWhite
      ParentBackground = False
      TabOrder = 5
      object lblCap6: TLabel
        Left = 16
        Top = 12
        Width = 181
        Height = 20
        AutoSize = False
        Caption = 'Blocked platforms'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal6: TLabel
        Left = 16
        Top = 38
        Width = 181
        Height = 32
        AutoSize = False
        Caption = '0'
        EllipsisPosition = epEndEllipsis
        Font.Height = -27
        Font.Style = [fsBold]
        ParentFont = False
      end
    end
  end
  object pnlChart: TPanel
    Left = 0
    Top = 246
    Width = 1280
    Height = 384
    Align = alClient
    BevelOuter = bvNone
    Color = clWhite
    ParentBackground = False
    TabOrder = 4
    object lblChartCap: TLabel
      Left = 14
      Top = 8
      Width = 1252
      Height = 20
      Align = alTop
      Caption = '   Heap delta per cycle (KB, relative to baseline)'
      Font.Style = [fsBold]
      ParentFont = False
      Layout = tlCenter
    end
    object pbChart: TPaintBox
      Left = 0
      Top = 32
      Width = 1280
      Height = 352
      Align = alClient
      OnPaint = pbChartPaint
    end
  end
  object tmrRefresh: TTimer
    Interval = 400
    OnTimer = tmrRefreshTimer
    Left = 8
    Top = 8
  end
end
