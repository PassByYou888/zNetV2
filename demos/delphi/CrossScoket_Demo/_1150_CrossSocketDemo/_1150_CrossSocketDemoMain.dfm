object FormDemo: TFormDemo
  Left = 0
  Top = 0
  Caption = 'CrossSocket 1150 - Scale lab'
  ClientHeight = 820
  ClientWidth = 1280
  Color = 16316149
  Constraints.MinHeight = 720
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
    Top = 640
    Width = 1280
    Height = 180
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
      Caption = '   Run log'
      Font.Style = [fsBold]
      ParentFont = False
      Layout = tlCenter
    end
    object mmoLog: TMemo
      Left = 0
      Top = 28
      Width = 1280
      Height = 152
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
      ScrollBars = ssVertical
      TabOrder = 0
      WordWrap = True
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
      Height = 34
      AutoSize = False
      Caption = 'CrossSocket 1150 - Scale lab'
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
        'Two engines in one process: an echo listener plus a load generator. It reports the socket ceiling of this machine, and names the wall it hits.'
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
        'Path: set target / payload / io threads -> Start -> watch the curve climb, or fold at the port ceiling -> Stop tears it all down.'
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
    object lblTarget: TLabel
      Left = 20
      Top = 19
      Width = 100
      Height = 20
      Caption = 'Target conns'
    end
    object lblPayload: TLabel
      Left = 240
      Top = 19
      Width = 78
      Height = 20
      Caption = 'Payload B'
    end
    object lblPort: TLabel
      Left = 424
      Top = 19
      Width = 34
      Height = 20
      Caption = 'Port'
    end
    object lblThreads: TLabel
      Left = 566
      Top = 19
      Width = 74
      Height = 20
      Caption = 'IO threads'
    end
    object lblState: TLabel
      Left = 1044
      Top = 19
      Width = 216
      Height = 20
      AutoSize = False
      Caption = 'Idle'
      EllipsisPosition = epEndEllipsis
      Font.Style = [fsBold]
      ParentFont = False
    end
    object edTarget: TEdit
      Left = 128
      Top = 13
      Width = 96
      Height = 27
      MaxLength = 6
      NumbersOnly = True
      TabOrder = 0
      Text = '2000'
    end
    object edPayload: TEdit
      Left = 326
      Top = 13
      Width = 72
      Height = 27
      MaxLength = 5
      NumbersOnly = True
      TabOrder = 1
      Text = '64'
    end
    object edPort: TEdit
      Left = 464
      Top = 13
      Width = 76
      Height = 27
      Color = 15790320
      ReadOnly = True
      TabOrder = 2
      Text = '9300'
    end
    object edThreads: TEdit
      Left = 648
      Top = 13
      Width = 56
      Height = 27
      MaxLength = 2
      NumbersOnly = True
      TabOrder = 3
      Text = '4'
    end
    object btnStart: TButton
      Left = 740
      Top = 10
      Width = 96
      Height = 36
      Caption = 'Start'
      Font.Style = [fsBold]
      ParentFont = False
      TabOrder = 4
      OnClick = btnStartClick
    end
    object btnStop: TButton
      Left = 844
      Top = 10
      Width = 92
      Height = 36
      Caption = 'Stop'
      Enabled = False
      TabOrder = 5
      OnClick = btnStopClick
    end
    object btnClear: TButton
      Left = 944
      Top = 10
      Width = 104
      Height = 36
      Caption = 'Clear log'
      TabOrder = 6
      OnClick = btnClearClick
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
        Caption = 'TCP connected'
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
        Caption = 'Peak'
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
        Caption = 'Connecting'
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
        Caption = 'Server alive'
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
        Caption = 'Msg / s'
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
        Caption = 'Failed / elapsed'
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
        Caption = '0 / 0'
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
    Height = 394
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
      Caption = 
        '   Connected sockets over time (250 ms sample, dashed line is the target)'
      Font.Style = [fsBold]
      ParentFont = False
      Layout = tlCenter
    end
    object pbChart: TPaintBox
      Left = 0
      Top = 32
      Width = 1280
      Height = 362
      Align = alClient
      OnPaint = pbChartPaint
    end
  end
  object tmrRefresh: TTimer
    Interval = 250
    OnTimer = tmrRefreshTimer
    Left = 8
    Top = 8
  end
end
