object FormLogServer: TFormLogServer
  Left = 0
  Top = 0
  Caption = 'ZNet C4 日志池 · 服务端（1450）'
  ClientHeight = 940
  ClientWidth = 1120
  Color = 15922165
  Constraints.MinHeight = 640
  Constraints.MinWidth = 960
  DoubleBuffered = True
  Font.Charset = DEFAULT_CHARSET
  Font.Color = 2105376
  Font.Height = -15
  Font.Name = 'Microsoft YaHei UI'
  Font.Style = []
  Position = poScreenCenter
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  PixelsPerInch = 96
  TextHeight = 20
  object FHeader: TPanel
    Left = 0
    Top = 0
    Width = 1120
    Height = 92
    Align = alTop
    BevelOuter = bvNone
    Caption = ''
    Color = 16777215
    ParentBackground = False
    ParentColor = False
    TabOrder = 0
    object FTitle: TLabel
      Left = 24
      Top = 14
      Width = 260
      Height = 38
      Caption = 'C4 日志池 · 服务端'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2105376
      Font.Height = -29
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Transparent = True
    end
    object FSub: TLabel
      Left = 24
      Top = 52
      Width = 760
      Height = 20
      Caption = '官方 C4 库 Log：客户端往里投一行，服务端落盘；按时间和关键字都能拉回来'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 5921370
      Font.Height = -15
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Transparent = True
    end
    object FBadge: TLabel
      Left = 836
      Top = 20
      Width = 260
      Height = 20
      Alignment = taRightJustify
      Anchors = [akTop, akRight]
      Caption = '未连接'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 5921370
      Font.Height = -15
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Transparent = True
    end
  end
  object FStatus: TPanel
    Left = 0
    Top = 906
    Width = 1120
    Height = 34
    Align = alBottom
    BevelOuter = bvNone
    Caption = ''
    Color = 15593458
    ParentBackground = False
    ParentColor = False
    TabOrder = 1
    object FStatusLeft: TLabel
      Left = 16
      Top = 9
      Width = 520
      Height = 18
      Caption = ''
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 5921370
      Font.Height = -13
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Transparent = True
    end
    object FStatusRight: TLabel
      Left = 864
      Top = 9
      Width = 240
      Height = 18
      Alignment = taRightJustify
      Anchors = [akTop, akRight]
      Caption = ''
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 5921370
      Font.Height = -13
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Transparent = True
    end
  end
  object FScroll: TScrollBox
    Left = 0
    Top = 92
    Width = 1120
    Height = 814
    Align = alClient
    BorderStyle = bsNone
    Color = 15922165
    ParentColor = False
    TabOrder = 2
    object FCardEndBox: TPanel
      Left = 12
      Top = 8
      Width = 1096
      Height = 120
      AlignWithMargins = True
      Margins.Left = 12
      Margins.Top = 8
      Margins.Right = 12
      Margins.Bottom = 12
      Align = alTop
      BevelInner = bvNone
      BevelOuter = bvNone
      BorderStyle = bsNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 0
      object FCardEndAccent: TShape
        Left = 0
        Top = 0
        Width = 4
        Height = 42
        Brush.Color = 12607488
        Pen.Color = 12607488
        Shape = stRectangle
      end
      object FCardEndTitle: TLabel
        Left = 20
        Top = 12
        Width = 100
        Height = 20
        Caption = '服务端点'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -17
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCardEndBody: TPanel
        Left = 20
        Top = 42
        Width = 1060
        Height = 78
        Anchors = [akLeft, akTop, akRight, akBottom]
        BevelInner = bvNone
        BevelOuter = bvNone
        BorderStyle = bsNone
        Caption = ''
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 0
        object FCapHost: TLabel
          Left = 0
          Top = 2
          Width = 60
          Height = 18
          Caption = '监听地址'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdHost: TEdit
          Left = 0
          Top = 20
          Width = 180
          Height = 32
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 0
          Text = '0.0.0.0'
        end
        object FCapPort: TLabel
          Left = 196
          Top = 2
          Width = 30
          Height = 18
          Caption = '端口'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdPort: TEdit
          Left = 196
          Top = 20
          Width = 90
          Height = 32
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 1
          Text = '10240'
        end
        object FBtnStart: TButton
          Left = 302
          Top = 18
          Width = 110
          Height = 36
          Caption = '启动服务'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          TabOrder = 2
          OnClick = BtnStartClick
        end
        object FBtnStop: TButton
          Left = 420
          Top = 18
          Width = 110
          Height = 36
          Caption = '停止服务'
          Enabled = False
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 3
          OnClick = BtnStopClick
        end
        object FLamp: TShape
          Left = 552
          Top = 27
          Width = 12
          Height = 12
          Brush.Color = 11843774
          Pen.Color = 11843774
          Shape = stCircle
        end
        object FState: TLabel
          Left = 570
          Top = 22
          Width = 60
          Height = 20
          Caption = '未启动'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 5921370
          Font.Height = -15
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FHint: TLabel
          Left = 0
          Top = 54
          Width = 1000
          Height = 18
          Caption = '点「启动服务」→ 1451「连接」→ 投几行再查回来；这里能看到每个库积了多少条'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
      end
    end
    object FCardPoolBox: TPanel
      Left = 12
      Top = 140
      Width = 1096
      Height = 240
      AlignWithMargins = True
      Margins.Left = 12
      Margins.Top = 0
      Margins.Right = 12
      Margins.Bottom = 12
      Align = alTop
      BevelInner = bvNone
      BevelOuter = bvNone
      BorderStyle = bsNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 1
      object FCardPoolAccent: TShape
        Left = 0
        Top = 0
        Width = 4
        Height = 42
        Brush.Color = 12607488
        Pen.Color = 12607488
        Shape = stRectangle
      end
      object FCardPoolTitle: TLabel
        Left = 20
        Top = 12
        Width = 180
        Height = 20
        Caption = '日志库（服务端实况）'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -17
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCardPoolBody: TPanel
        Left = 20
        Top = 42
        Width = 1060
        Height = 198
        Anchors = [akLeft, akTop, akRight, akBottom]
        BevelInner = bvNone
        BevelOuter = bvNone
        BorderStyle = bsNone
        Caption = ''
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 0
        object FPoolBox: TPaintBox
          Left = 0
          Top = 0
          Width = 1060
          Height = 198
          Align = alClient
        end
      end
    end
    object FCardStatBox: TPanel
      Left = 12
      Top = 392
      Width = 1096
      Height = 120
      AlignWithMargins = True
      Margins.Left = 12
      Margins.Top = 0
      Margins.Right = 12
      Margins.Bottom = 12
      Align = alTop
      BevelInner = bvNone
      BevelOuter = bvNone
      BorderStyle = bsNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 2
      object FCardStatAccent: TShape
        Left = 0
        Top = 0
        Width = 4
        Height = 42
        Brush.Color = 12607488
        Pen.Color = 12607488
        Shape = stRectangle
      end
      object FCardStatTitle: TLabel
        Left = 20
        Top = 12
        Width = 80
        Height = 20
        Caption = '计数'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -17
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCardStatBody: TPanel
        Left = 20
        Top = 42
        Width = 1060
        Height = 78
        Anchors = [akLeft, akTop, akRight, akBottom]
        BevelInner = bvNone
        BevelOuter = bvNone
        BorderStyle = bsNone
        Caption = ''
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 0
        object FStatGrid: TGridPanel
          Left = 0
          Top = 0
          Width = 1060
          Height = 78
          Align = alClient
          BevelOuter = bvNone
          Color = 16777215
          ParentBackground = False
          ParentColor = False
          ColumnCollection = <
            item
              Value = 25.000000000000000000
            end
            item
              Value = 25.000000000000000000
            end
            item
              Value = 25.000000000000000000
            end
            item
              Value = 25.000000000000000000
            end>
          ControlCollection = <
            item
              Column = 0
              Control = FStatCap1
              Row = 0
            end
            item
              Column = 1
              Control = FStatCap2
              Row = 0
            end
            item
              Column = 2
              Control = FStatCap3
              Row = 0
            end
            item
              Column = 3
              Control = FStatCap4
              Row = 0
            end
            item
              Column = 0
              Control = FStatVal1
              Row = 1
            end
            item
              Column = 1
              Control = FStatVal2
              Row = 1
            end
            item
              Column = 2
              Control = FStatVal3
              Row = 1
            end
            item
              Column = 3
              Control = FStatVal4
              Row = 1
            end>
          ExpandStyle = emFixedSize
          RowCollection = <
            item
              SizeStyle = ssPercent
              Value = 40.000000000000000000
            end
            item
              SizeStyle = ssPercent
              Value = 60.000000000000000000
            end>
          TabOrder = 0
          object FStatCap1: TLabel
            Left = 1
            Top = 1
            Width = 264
            Height = 30
            Margins.Left = 4
            Margins.Top = 2
            Margins.Right = 4
            Margins.Bottom = 0
            Align = alClient
            Caption = '在线客户端'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = 9211020
            Font.Height = -13
            Font.Name = 'Microsoft YaHei UI'
            Font.Style = []
            ParentFont = False
            Transparent = True
          end
          object FStatCap2: TLabel
            Left = 266
            Top = 1
            Width = 264
            Height = 30
            Margins.Left = 4
            Margins.Top = 2
            Margins.Right = 4
            Margins.Bottom = 0
            Align = alClient
            Caption = '日志库'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = 9211020
            Font.Height = -13
            Font.Name = 'Microsoft YaHei UI'
            Font.Style = []
            ParentFont = False
            Transparent = True
          end
          object FStatCap3: TLabel
            Left = 531
            Top = 1
            Width = 264
            Height = 30
            Margins.Left = 4
            Margins.Top = 2
            Margins.Right = 4
            Margins.Bottom = 0
            Align = alClient
            Caption = '总行数'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = 9211020
            Font.Height = -13
            Font.Name = 'Microsoft YaHei UI'
            Font.Style = []
            ParentFont = False
            Transparent = True
          end
          object FStatCap4: TLabel
            Left = 796
            Top = 1
            Width = 264
            Height = 30
            Margins.Left = 4
            Margins.Top = 2
            Margins.Right = 4
            Margins.Bottom = 0
            Align = alClient
            Caption = '最大库'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = 9211020
            Font.Height = -13
            Font.Name = 'Microsoft YaHei UI'
            Font.Style = []
            ParentFont = False
            Transparent = True
          end
          object FStatVal1: TLabel
            Left = 1
            Top = 32
            Width = 264
            Height = 45
            Margins.Left = 4
            Margins.Top = 0
            Margins.Right = 4
            Margins.Bottom = 2
            Align = alClient
            Caption = '—'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = 2105376
            Font.Height = -35
            Font.Name = 'Microsoft YaHei UI'
            Font.Style = [fsBold]
            ParentFont = False
            Transparent = True
          end
          object FStatVal2: TLabel
            Left = 266
            Top = 32
            Width = 264
            Height = 45
            Margins.Left = 4
            Margins.Top = 0
            Margins.Right = 4
            Margins.Bottom = 2
            Align = alClient
            Caption = '—'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = 2105376
            Font.Height = -35
            Font.Name = 'Microsoft YaHei UI'
            Font.Style = [fsBold]
            ParentFont = False
            Transparent = True
          end
          object FStatVal3: TLabel
            Left = 531
            Top = 32
            Width = 264
            Height = 45
            Margins.Left = 4
            Margins.Top = 0
            Margins.Right = 4
            Margins.Bottom = 2
            Align = alClient
            Caption = '—'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = 2105376
            Font.Height = -35
            Font.Name = 'Microsoft YaHei UI'
            Font.Style = [fsBold]
            ParentFont = False
            Transparent = True
          end
          object FStatVal4: TLabel
            Left = 796
            Top = 32
            Width = 264
            Height = 45
            Margins.Left = 4
            Margins.Top = 0
            Margins.Right = 4
            Margins.Bottom = 2
            Align = alClient
            Caption = '—'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = 2105376
            Font.Height = -35
            Font.Name = 'Microsoft YaHei UI'
            Font.Style = [fsBold]
            ParentFont = False
            Transparent = True
          end
        end
      end
    end
    object FCardLogBox: TPanel
      Left = 12
      Top = 524
      Width = 1096
      Height = 140
      AlignWithMargins = True
      Margins.Left = 12
      Margins.Top = 0
      Margins.Right = 12
      Margins.Bottom = 12
      Align = alTop
      BevelInner = bvNone
      BevelOuter = bvNone
      BorderStyle = bsNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 3
      object FCardLogAccent: TShape
        Left = 0
        Top = 0
        Width = 4
        Height = 42
        Brush.Color = 11843774
        Pen.Color = 11843774
        Shape = stRectangle
      end
      object FCardLogTitle: TLabel
        Left = 20
        Top = 12
        Width = 60
        Height = 20
        Caption = '日志'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -17
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCardLogBody: TPanel
        Left = 20
        Top = 42
        Width = 1060
        Height = 98
        Anchors = [akLeft, akTop, akRight, akBottom]
        BevelInner = bvNone
        BevelOuter = bvNone
        BorderStyle = bsNone
        Caption = ''
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 0
        object FLogMemo: TMemo
          Left = 0
          Top = 0
          Width = 1060
          Height = 98
          Align = alClient
          BorderStyle = bsNone
          Color = 16777215
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -13
          Font.Name = 'Consolas'
          Font.Style = []
          ParentFont = False
          ReadOnly = True
          ScrollBars = ssVertical
          TabOrder = 0
        end
      end
    end
  end
  object FTimer: TTimer
    Enabled = False
    Interval = 150
    OnTimer = TimerTick
    Left = 24
    Top = 24
  end
end
