object FormFS3VaultClient: TFormFS3VaultClient
  Left = 0
  Top = 0
  Caption = 'ZNet C4 FS3 文件柜 · 客户端（1498）'
  ClientHeight = 1000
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
      Caption = 'C4 FS3 文件柜 · 客户端'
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
      Caption = '替代网盘那一槽：文件按名投进柜子、同一份内容换个名字再投一个字节都不传、能按字节区间取回，还能给文件定寿命，到点服务端自己删'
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
    Top = 966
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
    Height = 874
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
      Height = 112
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
        Height = 70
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
          Text = '10385'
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
          Left = 542
          Top = 27
          Width = 12
          Height = 12
          Brush.Color = 11843774
          Pen.Color = 11843774
          Shape = stCircle
        end
        object FState: TLabel
          Left = 560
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
          Top = 52
          Width = 1040
          Caption = '先起 1497 再点「连接」；连上后清单每三秒自己回来一次'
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
      Height = 320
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
        Caption = '文件柜（服务端有什么）'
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
        Height = 278
        Anchors = [akLeft, akTop, akRight, akBottom]
        BevelOuter = bvNone
        Caption = ''
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 0
        object FListBox: TPaintBox
          Left = 0
          Top = 58
          Width = 1060
          Height = 218
          Anchors = [akLeft, akTop, akRight, akBottom]
        end
        object FBtnRefresh: TButton
          Left = 0
          Top = 2
          Width = 110
          Height = 36
          Caption = '刷新清单'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          OnClick = BtnRefreshClick
          TabOrder = 0
        end
        object FCard2Ctl2: TLabel
          Left = 126
          Top = 2
          AutoSize = True
          Caption = '删除：填名字（块也行）'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdDel: TEdit
          Left = 126
          Top = 20
          Width = 240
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
        object FBtnDel: TButton
          Left = 376
          Top = 18
          Width = 140
          Height = 36
          Caption = '从柜子里删掉'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          OnClick = BtnDelClick
          TabOrder = 2
        end
        object FListState: TLabel
          Left = 532
          Top = 22
          Width = 480
          Caption = '还没连上'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 5921370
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
      Height = 158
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
        Caption = '投递（客户端切块 → 每块一次 Post_File_M）'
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
        Height = 116
        Anchors = [akLeft, akTop, akRight, akBottom]
        BevelOuter = bvNone
        Caption = ''
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 0
        object FCard3Ctl8: TLabel
          Left = 910
          Top = 2
          AutoSize = True
          Caption = '寿命(秒, 0=永久)'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdLife: TEdit
          Left = 910
          Top = 20
          Width = 140
          Height = 32
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 4
          Text = '0'
        end
        object FCard3Ctl1: TLabel
          Left = 0
          Top = 2
          AutoSize = True
          Caption = '本地文件'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdFile: TEdit
          Left = 0
          Top = 20
          Width = 560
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
        object FBtnSample: TButton
          Left = 576
          Top = 18
          Width = 200
          Height = 36
          Caption = '造一个 12 MB 的样例包'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          OnClick = BtnSampleClick
          TabOrder = 1
        end
        object FBtnPost: TButton
          Left = 790
          Top = 18
          Width = 110
          Height = 36
          Caption = '投进去'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          OnClick = BtnPostClick
          TabOrder = 2
        end
        object FBtnPostCopy: TButton
          Left = 0
          Top = 56
          Width = 280
          Height = 36
          Caption = '同内容换名再投（看它不传字节）'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          OnClick = BtnPostCopyClick
          TabOrder = 3
        end
        object FBtnBatch: TButton
          Left = 290
          Top = 56
          Width = 200
          Height = 36
          Caption = '整个目录投一遍'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          OnClick = BtnBatchClick
          TabOrder = 6
        end
        object FPostState: TLabel
          Left = 505
          Top = 62
          Width = 520
          Caption = '还没投过'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 5921370
          Font.Height = -15
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FCard3Ctl7: TLabel
          Left = 0
          Top = 96
          Width = 1040
          Caption = '12 MB 切成几十块「样例包.bin@000」起；换个名字再投，块按 MD5 命中只记引用'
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
      Height = 178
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
        Caption = '取回（按块拼回、或对单块按段取）'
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
        Height = 136
        Anchors = [akLeft, akTop, akRight, akBottom]
        BevelOuter = bvNone
        Caption = ''
        Color = 16777215
        ParentBackground = False
        ParentColor = False
        TabOrder = 0
        object FCard4Ctl1: TLabel
          Left = 0
          Top = 2
          AutoSize = True
          Caption = '取哪个（逻辑名或块名）'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdTake: TEdit
          Left = 0
          Top = 20
          Width = 260
          Height = 32
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 0
          Text = '样例包.bin'
        end
        object FCard4Ctl3: TLabel
          Left = 272
          Top = 2
          AutoSize = True
          Caption = '起点（字节）'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdFrom: TEdit
          Left = 272
          Top = 20
          Width = 120
          Height = 32
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 1
          Text = '0'
        end
        object FCard4Ctl5: TLabel
          Left = 404
          Top = 2
          AutoSize = True
          Caption = '长度（字节）'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FEdLen: TEdit
          Left = 404
          Top = 20
          Width = 120
          Height = 32
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          TabOrder = 2
          Text = '1048576'
        end
        object FBtnTakeAll: TButton
          Left = 540
          Top = 18
          Width = 100
          Height = 36
          Caption = '取整份'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          OnClick = BtnTakeAllClick
          TabOrder = 3
        end
        object FBtnTakeRange: TButton
          Left = 648
          Top = 18
          Width = 130
          Height = 36
          Caption = '对单块取这一段'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          OnClick = BtnTakeRangeClick
          TabOrder = 4
        end
        object FBtnResume: TButton
          Left = 786
          Top = 18
          Width = 214
          Height = 36
          Caption = '续传（只取缺的块）'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -16
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          OnClick = BtnResumeClick
          TabOrder = 5
        end
        object FTakeState: TLabel
          Left = 0
          Top = 58
          Width = 1040
          Caption = '还没取过'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 5921370
          Font.Height = -15
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FCard4Ctl11: TLabel
          Left = 0
          Top = 86
          Width = 1040
          Caption = '取整份按序取回拼成 FS3VaultLocal\取回\样例包.bin；续传先看本地拼到第几块，只取剩下的'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 9211020
          Font.Height = -13
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Transparent = True
        end
        object FCard4Ctl12: TLabel
          Left = 0
          Top = 110
          Width = 1040
          Caption = '想亲眼看断点：取整份之后把本地文件截短（或删掉），再点一次「续传」——它只补缺的那几块'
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
    object FCard5: TPanel
      AlignWithMargins = True
      Left = 12
      Top = 0
      Width = 1096
      Height = 113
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
        Height = 71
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
          Height = 71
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
            Caption = '分片大小'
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
            Caption = '服务端库'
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
            Caption = '条目数'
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
            Caption = '取回次数'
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
    object FCard6: TPanel
      AlignWithMargins = True
      Left = 12
      Top = 0
      Width = 1096
      Height = 140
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
        Height = 98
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
          Height = 98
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
