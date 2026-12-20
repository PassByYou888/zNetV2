object FormLogHubClient: TFormLogHubClient
  Left = 0
  Top = 0
  Caption = 'ZNet C4 日志汇聚台 · 查看方（1477）'
  ClientHeight = 1040
  ClientWidth = 1120
  Color = 15922165
  Constraints.MinHeight = 640
  Constraints.MinWidth = 1136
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
      AutoSize = True
      Caption = 'C4 日志汇聚台 · 查看方'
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
      AutoSize = True
      Caption = '按「上次看到第几条」向 1476 要增量；过滤器只影响显示，游标照常往前走'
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
      Caption = ''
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
    Top = 1006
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
      AutoSize = True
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
      Left = 856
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
    Height = 914
    HorzScrollBar.Visible = False
    VertScrollBar.Smooth = True
    VertScrollBar.Tracking = True
    Align = alClient
    AutoScroll = True
    BorderStyle = bsNone
    Color = 15922165
    ParentColor = False
    TabOrder = 2
    object FCard1: TPanel
      AlignWithMargins = True
      Left = 12
      Top = 0
      Width = 1096
      Height = 120
      Margins.Left = 12
      Margins.Top = 8
      Margins.Right = 12
      Margins.Bottom = 12
      Align = alTop
      BevelOuter = bvNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 0
      object FCard1Accent: TShape
        Left = 0
        Top = 0
        Width = 4
        Height = 42
        Brush.Color = 12607488
        Pen.Color = 12607488
        Shape = stRectangle
      end
      object FCard1Title: TLabel
        Left = 20
        Top = 12
        AutoSize = True
        Caption = '连接'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -17
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCard1Body: TPanel
        Left = 20
        Top = 42
        Width = 1060
        Height = 78
        Anchors = [akLeft, akTop, akRight, akBottom]
        BevelOuter = bvNone
        Caption = ''
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 0
        object FCard1Ctl1: TLabel
          Left = 0
          Top = 2
          AutoSize = True
          Caption = '服务端点'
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
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 0
          Text = '127.0.0.1'
        end
        object FCard1Ctl3: TLabel
          Left = 196
          Top = 2
          AutoSize = True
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
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 1
          Text = '10380'
        end
        object FBtnConnect: TButton
          Left = 302
          Top = 18
          Width = 100
          Height = 36
          Caption = '连接'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          OnClick = BtnConnectClick
          TabOrder = 2
        end
        object FBtnClose: TButton
          Left = 410
          Top = 18
          Width = 100
          Height = 36
          Caption = '断开'
          Enabled = False
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          OnClick = BtnCloseClick
          TabOrder = 3
        end
        object FLamp: TShape
          Left = 526
          Top = 27
          Width = 12
          Height = 12
          Brush.Color = 11843774
          Pen.Color = 11843774
          Shape = stCircle
        end
        object FState: TLabel
          Left = 544
          Top = 22
          AutoSize = True
          Caption = '未连接'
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
          Top = 50
          Width = 1060
          Caption = '点「连接」→ 1476「启动服务」→「灌一批」写进日志 → 这里每 0.4 秒按游标取增量；把 1476 关掉再开，日志还在（库里）'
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
    object FCard2: TPanel
      AlignWithMargins = True
      Left = 12
      Top = 0
      Width = 1096
      Height = 176
      Margins.Left = 12
      Margins.Top = 0
      Margins.Right = 12
      Margins.Bottom = 12
      Align = alTop
      BevelOuter = bvNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 1
      object FCard2Accent: TShape
        Left = 0
        Top = 0
        Width = 4
        Height = 42
        Brush.Color = 12607488
        Pen.Color = 12607488
        Shape = stRectangle
      end
      object FCard2Title: TLabel
        Left = 20
        Top = 12
        AutoSize = True
        Caption = '造日志（模拟三个来源推上来）'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -17
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCard2Body: TPanel
        Left = 20
        Top = 42
        Width = 1060
        Height = 134
        Anchors = [akLeft, akTop, akRight, akBottom]
        BevelOuter = bvNone
        Caption = ''
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 0
        object FCard2Ctl1: TLabel
          Left = 0
          Top = 2
          AutoSize = True
          Caption = '来源'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdSendSource: TEdit
          Left = 0
          Top = 20
          Width = 150
          Height = 32
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 0
          Text = '演示台'
        end
        object FCard2Ctl3: TLabel
          Left = 166
          Top = 2
          AutoSize = True
          Caption = '单条级别'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FCard2Ctl4: TLabel
          Left = 292
          Top = 2
          AutoSize = True
          Caption = '一批条数'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdCount: TEdit
          Left = 292
          Top = 20
          Width = 80
          Height = 32
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 1
          Text = '600'
        end
        object FBtnFeed: TButton
          Left = 384
          Top = 18
          Width = 180
          Height = 36
          Caption = '灌一批（三来源随机）'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          OnClick = BtnFeedClick
          TabOrder = 2
        end
        object FCard2Ctl7: TLabel
          Left = 0
          Top = 60
          AutoSize = True
          Caption = '单条内容'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdOne: TEdit
          Left = 0
          Top = 78
          Width = 620
          Height = 32
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 3
          Text = '用户 u-1024 登录成功'
        end
        object FBtnOne: TButton
          Left = 632
          Top = 76
          Width = 120
          Height = 36
          Caption = '发这一条'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          OnClick = BtnOneClick
          TabOrder = 4
        end
        object FFeedHint: TLabel
          Left = 0
          Top = 116
          Width = 1060
          Caption = '服务端每收到 200 条就把它们写成一个 FS3 块；关掉 1476 再开，序号接着往下走'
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
    object FCard3: TPanel
      AlignWithMargins = True
      Left = 12
      Top = 0
      Width = 1096
      Height = 126
      Margins.Left = 12
      Margins.Top = 0
      Margins.Right = 12
      Margins.Bottom = 12
      Align = alTop
      BevelOuter = bvNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 2
      object FCard3Accent: TShape
        Left = 0
        Top = 0
        Width = 4
        Height = 42
        Brush.Color = 12607488
        Pen.Color = 12607488
        Shape = stRectangle
      end
      object FCard3Title: TLabel
        Left = 20
        Top = 12
        AutoSize = True
        Caption = '过滤器（只影响这一屏）'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -17
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCard3Body: TPanel
        Left = 20
        Top = 42
        Width = 1060
        Height = 84
        Anchors = [akLeft, akTop, akRight, akBottom]
        BevelOuter = bvNone
        Caption = ''
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 0
        object FCard3Ctl1: TLabel
          Left = 0
          Top = 2
          AutoSize = True
          Caption = '只看级别'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FCard3Ctl2: TLabel
          Left = 136
          Top = 2
          AutoSize = True
          Caption = '来源含'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdFilterSource: TEdit
          Left = 136
          Top = 20
          Width = 160
          Height = 32
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 0
          Text = ''
        end
        object FCard3Ctl4: TLabel
          Left = 312
          Top = 2
          AutoSize = True
          Caption = '内容含'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdFilterKey: TEdit
          Left = 312
          Top = 20
          Width = 180
          Height = 32
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 1
          Text = ''
        end
        object FBtnClearView: TButton
          Left = 508
          Top = 18
          Width = 100
          Height = 36
          Caption = '清屏'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          OnClick = BtnClearViewClick
          TabOrder = 2
        end
        object FBtnReload: TButton
          Left = 616
          Top = 18
          Width = 120
          Height = 36
          Caption = '从头重取'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          OnClick = BtnReloadClick
          TabOrder = 3
        end
        object FFilterHint: TLabel
          Left = 0
          Top = 62
          Width = 1060
          Caption = '清屏只擦这一屏，游标不动；「从头重取」把游标归零，从库里重新读一遍'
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
    object FCard4: TPanel
      AlignWithMargins = True
      Left = 12
      Top = 0
      Width = 1096
      Height = 206
      Margins.Left = 12
      Margins.Top = 0
      Margins.Right = 12
      Margins.Bottom = 12
      Align = alTop
      BevelOuter = bvNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 3
      object FCard4Accent: TShape
        Left = 0
        Top = 0
        Width = 4
        Height = 42
        Brush.Color = 12607488
        Pen.Color = 12607488
        Shape = stRectangle
      end
      object FCard4Title: TLabel
        Left = 20
        Top = 12
        AutoSize = True
        Caption = '日志流（新的在最上面）'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -17
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCard4Body: TPanel
        Left = 20
        Top = 42
        Width = 1060
        Height = 164
        Anchors = [akLeft, akTop, akRight, akBottom]
        BevelOuter = bvNone
        Caption = ''
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 0
        object FViewBox: TPaintBox
          Left = 0
          Top = 0
          Width = 1060
          Height = 164
          Anchors = [akLeft, akTop, akRight, akBottom]
        end
      end
    end
    object FCard5: TPanel
      AlignWithMargins = True
      Left = 12
      Top = 0
      Width = 1096
      Height = 114
      Margins.Left = 12
      Margins.Top = 0
      Margins.Right = 12
      Margins.Bottom = 12
      Align = alTop
      BevelOuter = bvNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 4
      object FCard5Accent: TShape
        Left = 0
        Top = 0
        Width = 4
        Height = 42
        Brush.Color = 12607488
        Pen.Color = 12607488
        Shape = stRectangle
      end
      object FCard5Title: TLabel
        Left = 20
        Top = 12
        AutoSize = True
        Caption = '计数'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -17
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCard5Body: TPanel
        Left = 20
        Top = 42
        Width = 1060
        Height = 72
        Anchors = [akLeft, akTop, akRight, akBottom]
        BevelOuter = bvNone
        Caption = ''
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 0
        object FStatGrid: TGridPanel
          Left = 0
          Top = 0
          Width = 1060
          Height = 72
          Anchors = [akLeft, akTop, akRight]
          BevelOuter = bvNone
          Caption = ''
          Color = 16777215
          ParentBackground = False
          ParentColor = False
          ColumnCollection = <
            item
              Value = 20.000000000000000000
            end
            item
              Value = 20.000000000000000000
            end
            item
              Value = 20.000000000000000000
            end
            item
              Value = 20.000000000000000000
            end
            item
              Value = 20.000000000000000000
            end>
          ControlCollection = <
            item
              Column = 0
              Control = FStatCap1
              Row = 0
            end
            item
              Column = 0
              Control = FStatVal1
              Row = 1
            end
            item
              Column = 1
              Control = FStatCap2
              Row = 0
            end
            item
              Column = 1
              Control = FStatVal2
              Row = 1
            end
            item
              Column = 2
              Control = FStatCap3
              Row = 0
            end
            item
              Column = 2
              Control = FStatVal3
              Row = 1
            end
            item
              Column = 3
              Control = FStatCap4
              Row = 0
            end
            item
              Column = 3
              Control = FStatVal4
              Row = 1
            end
            item
              Column = 4
              Control = FStatCap5
              Row = 0
            end
            item
              Column = 4
              Control = FStatVal5
              Row = 1
            end>
          RowCollection = <
            item
              Value = 30.000000000000000000
            end
            item
              Value = 70.000000000000000000
            end>
          TabOrder = 0
          object FStatCap1: TLabel
            Left = 0
            Top = 0
            AutoSize = True
            Caption = '已收到序号'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = 9211020
            Font.Height = -13
            Font.Name = 'Microsoft YaHei UI'
            Font.Style = []
            ParentFont = False
            Transparent = True
          end
          object FStatVal1: TLabel
            Left = 0
            Top = 0
            AutoSize = True
            Caption = '—'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = 2105376
            Font.Height = -35
            Font.Name = 'Microsoft YaHei UI'
            Font.Style = [fsBold]
            ParentFont = False
            Transparent = True
          end
          object FStatCap2: TLabel
            Left = 0
            Top = 0
            AutoSize = True
            Caption = '服务端总数'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = 9211020
            Font.Height = -13
            Font.Name = 'Microsoft YaHei UI'
            Font.Style = []
            ParentFont = False
            Transparent = True
          end
          object FStatVal2: TLabel
            Left = 0
            Top = 0
            AutoSize = True
            Caption = '—'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = 2105376
            Font.Height = -35
            Font.Name = 'Microsoft YaHei UI'
            Font.Style = [fsBold]
            ParentFont = False
            Transparent = True
          end
          object FStatCap3: TLabel
            Left = 0
            Top = 0
            AutoSize = True
            Caption = '落后'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = 9211020
            Font.Height = -13
            Font.Name = 'Microsoft YaHei UI'
            Font.Style = []
            ParentFont = False
            Transparent = True
          end
          object FStatVal3: TLabel
            Left = 0
            Top = 0
            AutoSize = True
            Caption = '—'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = 2105376
            Font.Height = -35
            Font.Name = 'Microsoft YaHei UI'
            Font.Style = [fsBold]
            ParentFont = False
            Transparent = True
          end
          object FStatCap4: TLabel
            Left = 0
            Top = 0
            AutoSize = True
            Caption = '本屏行数'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = 9211020
            Font.Height = -13
            Font.Name = 'Microsoft YaHei UI'
            Font.Style = []
            ParentFont = False
            Transparent = True
          end
          object FStatVal4: TLabel
            Left = 0
            Top = 0
            AutoSize = True
            Caption = '—'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = 2105376
            Font.Height = -35
            Font.Name = 'Microsoft YaHei UI'
            Font.Style = [fsBold]
            ParentFont = False
            Transparent = True
          end
          object FStatCap5: TLabel
            Left = 0
            Top = 0
            AutoSize = True
            Caption = '查询次数'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = 9211020
            Font.Height = -13
            Font.Name = 'Microsoft YaHei UI'
            Font.Style = []
            ParentFont = False
            Transparent = True
          end
          object FStatVal5: TLabel
            Left = 0
            Top = 0
            AutoSize = True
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
    object FCard6: TPanel
      AlignWithMargins = True
      Left = 12
      Top = 0
      Width = 1096
      Height = 124
      Margins.Left = 12
      Margins.Top = 0
      Margins.Right = 12
      Margins.Bottom = 12
      Align = alClient
      BevelOuter = bvNone
      Caption = ''
      Color = 16777215
      ParentBackground = False
      ParentColor = False
      TabOrder = 5
      Constraints.MinHeight = 96
      object FCard6Accent: TShape
        Left = 0
        Top = 0
        Width = 4
        Height = 42
        Brush.Color = 11843774
        Pen.Color = 11843774
        Shape = stRectangle
      end
      object FCard6Title: TLabel
        Left = 20
        Top = 12
        AutoSize = True
        Caption = '日志'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 2105376
        Font.Height = -17
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = [fsBold]
        ParentFont = False
        Transparent = True
      end
      object FCard6Body: TPanel
        Left = 20
        Top = 42
        Width = 1060
        Height = 82
        Anchors = [akLeft, akTop, akRight, akBottom]
        BevelOuter = bvNone
        Caption = ''
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 0
        object FLogMemo: TMemo
          Left = 0
          Top = 0
          Width = 1060
          Height = 82
          Align = alClient
          BorderStyle = bsNone
          Color = 16777215
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2105376
          Font.Height = -15
          Font.Name = 'Consolas'
          Font.Style = []
          ParentFont = False
          ReadOnly = True
          ScrollBars = ssVertical
          TabOrder = 0
          WordWrap = True
        end
      end
    end
  end
end
