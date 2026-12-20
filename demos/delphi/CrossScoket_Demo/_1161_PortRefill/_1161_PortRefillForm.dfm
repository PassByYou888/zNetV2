object FormPortRefill: TFormPortRefill
  Left = 0
  Top = 0
  Caption = 'CrossSocket 1161 - Port readback'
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
      Caption = 'CrossSocket 1161 - Port readback'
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
        'Listen on port 0, read the port the system handed out, dial it back: LocalPort must be a plain integer on every platform.'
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
        'Path: set transactions / bind address -> Start -> read the port span and the success count -> Stop to abort.'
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
    object lblTxns: TLabel
      Left = 20
      Top = 19
      Width = 90
      Height = 20
      Caption = 'Transactions'
    end
    object lblHost: TLabel
      Left = 246
      Top = 19
      Width = 74
      Height = 20
      Caption = 'Bind host'
    end
    object lblState: TLabel
      Left = 926
      Top = 19
      Width = 330
      Height = 20
      AutoSize = False
      Caption = 'Idle'
      EllipsisPosition = epEndEllipsis
      Font.Style = [fsBold]
      ParentFont = False
    end
    object edTxns: TEdit
      Left = 116
      Top = 13
      Width = 64
      Height = 27
      MaxLength = 3
      NumbersOnly = True
      TabOrder = 0
      Text = '20'
    end
    object edHost: TEdit
      Left = 326
      Top = 13
      Width = 120
      Height = 27
      MaxLength = 64
      TabOrder = 1
      Text = '127.0.0.1'
    end
    object btnStart: TButton
      Left = 470
      Top = 10
      Width = 96
      Height = 36
      Caption = 'Start'
      Font.Style = [fsBold]
      ParentFont = False
      TabOrder = 2
      OnClick = btnStartClick
    end
    object btnStop: TButton
      Left = 574
      Top = 10
      Width = 92
      Height = 36
      Caption = 'Stop'
      Enabled = False
      TabOrder = 3
      OnClick = btnStopClick
    end
    object btnClear: TButton
      Left = 674
      Top = 10
      Width = 104
      Height = 36
      Caption = 'Clear log'
      TabOrder = 4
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
        Caption = 'Txn'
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
        Caption = '0 / 0'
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
        Caption = 'Succeeded'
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
        Caption = 'Failed'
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
        Caption = 'Port span seen'
        EllipsisPosition = epEndEllipsis
        Font.Color = 6842728
        ParentFont = False
      end
      object lblVal4: TLabel
        Left = 16
        Top = 40
        Width = 180
        Height = 30
        AutoSize = False
        Caption = '--'
        EllipsisPosition = epEndEllipsis
        Font.Height = -21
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
        Caption = 'Average ms'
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
        Caption = '--'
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
        Caption = 'Handles'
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
        '   Round trip per transaction: listen on port 0 -> port read back -> dialled again (one point per transaction)'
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
    Interval = 30
    OnTimer = tmrRefreshTimer
    Left = 8
    Top = 8
  end
end
