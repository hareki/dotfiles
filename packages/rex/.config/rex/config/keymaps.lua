-- Keys for Rex's own actions. A key that belongs to a feature is bound in its file under features/

rex.bind('cmd+p', 'client.palette.toggle')

-- [[ Copy mode ]]
-- Takes h from move left, which left still does
rex.bind('copy/h', 'pane.copy_mode.yank')
rex.unbind('copy/y')
rex.bind('copy/i', 'pane.copy_mode.exit')

-- [[ Tabs ]]
rex.bind('cmd+[', 'client.tab.previous')
rex.bind('cmd+]', 'client.tab.next')

-- [[ Prefix: cmd+d ]]
rex.bind('cmd+d>shift+r', 'client.config.reload')

rex.bind('cmd+d>-', 'pane.split', { direction = 'down' })
rex.bind('cmd+d>\\', 'pane.split', { direction = 'right' })
rex.bind('cmd+d>z', 'pane.zoom')
-- Rex's own cmd+w closes nvim's buffer here
rex.bind('cmd+d>x', 'client.close')
rex.bind('cmd+d>n', 'client.tab.new')
rex.bind('cmd+d>shift+n', 'session.new')
-- TODO: sync the active pane's custom name to the tab once Rex has a way to:
-- https://discord.com/channels/1546797889009881158/1569758856836546683
rex.bind('cmd+d>r', 'pane.rename')

rex.bind('cmd+d>left', 'client.tab.move.backward')
rex.bind('cmd+d>right', 'client.tab.move.forward')

rex.bind('cmd+d>escape', 'pane.copy_mode.enter')
-- Rex's own cmd+f opens atuin search here
rex.bind('cmd+d>/', 'client.find.open')
-- Rex's own cmd+p opens the palette here
rex.bind('cmd+d>w', 'pane.go_to')
