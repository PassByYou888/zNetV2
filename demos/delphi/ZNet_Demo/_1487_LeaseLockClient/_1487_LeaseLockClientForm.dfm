object FormLeaseLockClient: TFormLeaseLockClient
  Left = 0
  Top = 0
  Caption = 'ZNet C4 租约锁 · 客户端（1487）'
  ClientHeight = 830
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
      Caption = 'C4 租约锁 · 客户端'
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
      Caption = '抢一把锁，抢到了就进临界区改一个共享计数；拿不到就排队，轮到你时服务端直接移交；不续租就等于放手'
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
    Top = 796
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
    Height = 704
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
      Height = 132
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
        Caption = '连接（主通道：c4-vm）'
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
        Height = 90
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
          Caption = '服务端地址'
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
          Width = 170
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
          Left = 186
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
          Left = 186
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
          Text = '10430'
        end
        object FCard1Ctl5: TLabel
          Left = 292
          Top = 2
          AutoSize = True
          Caption = '我的名字（同一把锁里必须唯一）'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdName: TEdit
          Left = 292
          Top = 20
          Width = 220
          Height = 32
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 2
          Text = ''
        end
        object FBtnConn: TButton
          Left = 528
          Top = 18
          Width = 90
          Height = 36
          Caption = '连接'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          OnClick = BtnConnClick
          TabOrder = 3
        end
        object FBtnDisc: TButton
          Left = 626
          Top = 18
          Width = 90
          Height = 36
          Caption = '断开'
          Enabled = False
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          OnClick = BtnDiscClick
          TabOrder = 4
        end
        object FLamp: TShape
          Left = 740
          Top = 27
          Width = 12
          Height = 12
          Brush.Color = 11843774
          Pen.Color = 11843774
          Shape = stCircle
        end
        object FState: TLabel
          Left = 758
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
          Top = 54
          Width = 1040
          Caption = '三个 1487 抢同一把锁、各跑 20 轮：谁拿到谁把 counter.txt 加一，最后一定是 60，不多不少'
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
      Height = 150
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
        Caption = '抢锁（锁名 + 租约 + 自动循环）'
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
        Height = 108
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
          Caption = '锁名'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdLock: TEdit
          Left = 0
          Top = 20
          Width = 200
          Height = 32
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 0
          Text = 'counter'
        end
        object FCard2Ctl3: TLabel
          Left = 216
          Top = 2
          AutoSize = True
          Caption = '租约（毫秒）'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdTTL: TEdit
          Left = 216
          Top = 20
          Width = 100
          Height = 32
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 1
          Text = '5000'
        end
        object FCard2Ctl5: TLabel
          Left = 332
          Top = 2
          AutoSize = True
          Caption = '自动轮数'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdRounds: TEdit
          Left = 332
          Top = 20
          Width = 70
          Height = 32
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 2
          Text = '20'
        end
        object FBtnTake: TButton
          Left = 0
          Top = 62
          Width = 100
          Height = 36
          Caption = '抢锁'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          OnClick = BtnTakeClick
          TabOrder = 3
        end
        object FBtnRenew: TButton
          Left = 110
          Top = 62
          Width = 110
          Height = 36
          Caption = '续租一次'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          OnClick = BtnRenewClick
          TabOrder = 4
        end
        object FBtnRelease: TButton
          Left = 230
          Top = 62
          Width = 100
          Height = 36
          Caption = '放手'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          OnClick = BtnReleaseClick
          TabOrder = 5
        end
        object FBtnAuto: TButton
          Left = 340
          Top = 62
          Width = 110
          Height = 36
          Caption = '自动循环'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          OnClick = BtnAutoClick
          TabOrder = 6
        end
        object FBtnStop: TButton
          Left = 460
          Top = 62
          Width = 70
          Height = 36
          Caption = '停'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          OnClick = BtnStopClick
          TabOrder = 7
        end
        object FCard2Ctl12: TLabel
          Left = 545
          Top = 70
          Width = 480
          Caption = '自动循环 = 抢锁 → 计数器加一 → 放手 → 立刻再抢；停手时会把锁交还'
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
      Height = 116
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
        Brush.Color = 4168260
        Pen.Color = 4168260
        Shape = stRectangle
      end
      object FCard3Title: TLabel
        Left = 20
        Top = 12
        AutoSize = True
        Caption = '我此刻的状态'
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
        Height = 74
        Anchors = [akLeft, akTop, akRight, akBottom]
        BevelOuter = bvNone
        Caption = ''
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 0
        object FStatGrid1: TGridPanel
          Left = 0
          Top = 0
          Width = 1060
          Height = 74
          Anchors = [akLeft, akTop, akRight]
          BevelOuter = bvNone
          Caption = ''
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
            Caption = '状态'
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
            Caption = '令牌'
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
            Caption = '还剩'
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
            Caption = '排在第'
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
        end
      end
    end
    object FCard4: TPanel
      AlignWithMargins = True
      Left = 12
      Top = 0
      Width = 1096
      Height = 120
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
        Caption = '计数'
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
        Height = 78
        Anchors = [akLeft, akTop, akRight, akBottom]
        BevelOuter = bvNone
        Caption = ''
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 0
        object FStatGrid2: TGridPanel
          Left = 0
          Top = 0
          Width = 1060
          Height = 76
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
              Control = FStatCap5
              Row = 0
            end
            item
              Column = 0
              Control = FStatVal5
              Row = 1
            end
            item
              Column = 1
              Control = FStatCap6
              Row = 0
            end
            item
              Column = 1
              Control = FStatVal6
              Row = 1
            end
            item
              Column = 2
              Control = FStatCap7
              Row = 0
            end
            item
              Column = 2
              Control = FStatVal7
              Row = 1
            end
            item
              Column = 3
              Control = FStatCap8
              Row = 0
            end
            item
              Column = 3
              Control = FStatVal8
              Row = 1
            end
            item
              Column = 4
              Control = FStatCap9
              Row = 0
            end
            item
              Column = 4
              Control = FStatVal9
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
          object FStatCap5: TLabel
            Left = 0
            Top = 0
            AutoSize = True
            Caption = '拿到次数'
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
          object FStatCap6: TLabel
            Left = 0
            Top = 0
            AutoSize = True
            Caption = '排队次数'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = 9211020
            Font.Height = -13
            Font.Name = 'Microsoft YaHei UI'
            Font.Style = []
            ParentFont = False
            Transparent = True
          end
          object FStatVal6: TLabel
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
          object FStatCap7: TLabel
            Left = 0
            Top = 0
            AutoSize = True
            Caption = '失败'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = 9211020
            Font.Height = -13
            Font.Name = 'Microsoft YaHei UI'
            Font.Style = []
            ParentFont = False
            Transparent = True
          end
          object FStatVal7: TLabel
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
          object FStatCap8: TLabel
            Left = 0
            Top = 0
            AutoSize = True
            Caption = '本机累加'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = 9211020
            Font.Height = -13
            Font.Name = 'Microsoft YaHei UI'
            Font.Style = []
            ParentFont = False
            Transparent = True
          end
          object FStatVal8: TLabel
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
          object FStatCap9: TLabel
            Left = 0
            Top = 0
            AutoSize = True
            Caption = '共享计数'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = 9211020
            Font.Height = -13
            Font.Name = 'Microsoft YaHei UI'
            Font.Style = []
            ParentFont = False
            Transparent = True
          end
          object FStatVal9: TLabel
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
    object FCard5: TPanel
      AlignWithMargins = True
      Left = 12
      Top = 0
      Width = 1096
      Height = 150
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
      TabOrder = 4
      Constraints.MinHeight = 96
      object FCard5Accent: TShape
        Left = 0
        Top = 0
        Width = 4
        Height = 42
        Brush.Color = 11843774
        Pen.Color = 11843774
        Shape = stRectangle
      end
      object FCard5Title: TLabel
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
      object FCard5Body: TPanel
        Left = 20
        Top = 42
        Width = 1060
        Height = 108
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
          Height = 108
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
