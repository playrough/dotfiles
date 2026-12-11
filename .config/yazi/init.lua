function Entity:padding()
	if not self._file.is_hovered then
		return " "
	end
	return ui.Span(" "):style(self:style())
end

function Linemode:padding()
	if not self._file.is_hovered then
		return " "
	end
	return ui.Span(" "):style(Entity:new(self._file):style())
end

function Tab:build()
	local c = self._chunks
	self._children = {
		Parent:new(c[1]:pad(ui.Pad(0, 0, 0, 1)), self._tab),
		Current:new(c[2], self._tab), -- bỏ pad trái/phải
		Preview:new(c[3]:pad(ui.Pad(0, 1, 0, 0)), self._tab),
		Rails:new(c, self._tab),
		Markers:new(c, self._tab),
	}
end

function Rails:redraw()
	return {}
end

function Status:mode()
	local mode
	if self._tab.mode.is_select then
		mode = "󰒅 SELECT" -- icon + text for select mode
	elseif self._tab.mode.is_unset then
		mode = "󰒆 UNSET" -- icon + text for unset mode
	else
		mode = "󰇥 NORMAL" -- icon + text for normal mode
	end

	local style = self:style()
	return ui.Line({
		ui.Span(th.status.sep_left.open):fg(style.main:bg()):bg(App.bg()),
		ui.Span(" " .. mode .. " "):style(style.main),
		ui.Span(th.status.sep_left.close):fg(style.main:bg()):bg(style.alt:bg()),
	})
end
