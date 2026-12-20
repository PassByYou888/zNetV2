object FormAccClient: TFormAccClient
  Left = 0
  Top = 0
  Caption = 'ZNet C4 账号台 · 客户端（1453）'
  ClientHeight = 940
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
      Caption = 'C4 账号台 · 客户端'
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
      Caption = '开户、登录、改口令：每一次都是问 1452 要答案，本地不留账号，也不留口令'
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
    Height = 814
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
          Caption = '服务地址'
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
          Text = '10250'
        end
        object FBtnJoin: TButton
          Left = 302
          Top = 18
          Width = 110
          Height = 36
          Caption = '连接'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          OnClick = BtnJoinClick
          TabOrder = 2
        end
        object FBtnLeave: TButton
          Left = 420
          Top = 18
          Width = 110
          Height = 36
          Caption = '断开'
          Enabled = False
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          OnClick = BtnLeaveClick
          TabOrder = 3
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
          Width = 980
          Caption = '先开 1452 起服务，再点「连接」；用户名的字节长度至少要够四个（中文两字即可）'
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
        Caption = '开户 · 登录 · 改口令'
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
          Caption = '用户名'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdUser: TEdit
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
          Text = '值班员甲'
        end
        object FCard2Ctl3: TLabel
          Left = 196
          Top = 2
          AutoSize = True
          Caption = '口令'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdPass: TEdit
          Left = 196
          Top = 20
          Width = 160
          Height = 32
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 1
          Text = 'znet-2026'
        end
        object FCard2Ctl5: TLabel
          Left = 372
          Top = 2
          AutoSize = True
          Caption = '新口令（改口令时用）'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdNewPass: TEdit
          Left = 372
          Top = 20
          Width = 160
          Height = 32
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 2
          Text = 'znet-2027'
        end
        object FCard2Ctl7: TButton
          Left = 552
          Top = 18
          Width = 110
          Height = 26
          Caption = '开一个户'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          OnClick = BtnRegClick
          TabOrder = 3
        end
        object FCard2Ctl8: TButton
          Left = 670
          Top = 18
          Width = 110
          Height = 26
          Caption = '登录试试'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          OnClick = BtnAuthClick
          TabOrder = 4
        end
        object FCard2Ctl9: TButton
          Left = 788
          Top = 18
          Width = 100
          Height = 26
          Caption = '改口令'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          OnClick = BtnChangeClick
          TabOrder = 5
        end
        object FCard2Ctl10: TButton
          Left = 896
          Top = 18
          Width = 130
          Height = 26
          Caption = '这个号在不在'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          OnClick = BtnExistsClick
          TabOrder = 6
        end
        object FCard2Ctl11: TLabel
          Left = 0
          Top = 56
          Width = 900
          Height = 18
          Caption = '开户成功之后用「登录试试」验一次；「这个号在不在」只回答存在性，不需要口令'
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
      Height = 246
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
        Caption = '结果（服务端原话）'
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
        Height = 204
        Anchors = [akLeft, akTop, akRight, akBottom]
        BevelOuter = bvNone
        Caption = ''
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 0
        object FResBox: TPaintBox
          Left = 0
          Top = 0
          Width = 1060
          Height = 204
          Anchors = [akLeft, akTop, akRight, akBottom]
        end
      end
    end
    object FCard4: TPanel
      AlignWithMargins = True
      Left = 12
      Top = 0
      Width = 1096
      Height = 119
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
        Height = 77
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
          Height = 75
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
              Value = 40.000000000000000000
            end
            item
              Value = 60.000000000000000000
            end>
          TabOrder = 0
          object FStatCap1: TLabel
            Left = 0
            Top = 0
            AutoSize = True
            Caption = '开户次数'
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
            Caption = '登录成功'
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
            Caption = '登录失败'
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
            Caption = '改过口令'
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
    object FCard5: TPanel
      AlignWithMargins = True
      Left = 12
      Top = 0
      Width = 1096
      Height = 130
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
        Height = 88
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
          Height = 88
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
