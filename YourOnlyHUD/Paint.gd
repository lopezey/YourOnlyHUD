extends Reference
# Row geometry shared by drawn health bars and widgets. Everything stays on
# whole pixels, so slanted ends, fills and frames line up with each other.

# Best straight lean through the shape, and its width once that is removed.
static func fit(spans,w,h,follow):
	var out = {"slope":0.0,"mid":h/2.0,"lo":0.0,"hi":float(w),"steps":{}}
	var ends = {}
	for span in spans:
		for y in range(span.position.y,span.end.y):
			if ends.has(y):
				ends[y] = [min(ends[y][0],span.position.x),max(ends[y][1],span.end.x)]
			else:
				ends[y] = [span.position.x,span.end.x]
	if not follow or ends.size()<2:
		return out
	var my = 0.0
	var mx = 0.0
	for y in ends:
		my += y
		mx += (ends[y][0]+ends[y][1])/2.0
	my /= ends.size()
	mx /= ends.size()
	var top = 0.0
	var bottom = 0.0
	for y in ends:
		top += (y-my)*((ends[y][0]+ends[y][1])/2.0-mx)
		bottom += (y-my)*(y-my)
	# Freehand drawings have no slant to follow. Guessing one stretches the frame.
	for y in ends:
		if abs((ends[y][0]+ends[y][1])/2.0-mx-top/bottom*(y-my))>1.5:
			return out
	out.slope = top/bottom
	out.mid = my
	out.lo = INF
	out.hi = -INF
	for y in ends:
		out.lo = min(out.lo,ends[y][0]-out.slope*(y-my))
		out.hi = max(out.hi,ends[y][1]-out.slope*(y-my))
	# Parallel ends: copy their exact staircase, so fills, dividers and the
	# outline step on the same rows as the shape itself.
	var first = ends.keys().min()
	var wide = ends[first][1]-ends[first][0]
	for y in ends:
		if ends[y][1]-ends[y][0]!=wide:
			return out
	for y in ends:
		out.steps[y] = ends[y][0]-ends[first][0]
	out.lo = ends[first][0]
	out.hi = ends[first][1]
	out.first = first
	out.last = ends.keys().max()
	return out

static func lean(f,y):
	# Row keys are whole numbers. A float would miss them.
	y = int(y)
	if f.steps.empty():
		return f.slope*(y-f.mid)
	if y<f.first:
		return round(f.slope*(y-f.first))
	if y>f.last:
		return f.steps[f.last]+round(f.slope*(y-f.last))
	return f.steps[y]

# The part of the shape between two values, 0 to 1. A pixel width draws a divider.
static func slices(spans,f,a,b,y0=0,y1=1000,px=0):
	var out = []
	if px==0 and b<=a:
		return out
	for span in spans:
		var y = max(y0,span.position.y)
		var end = min(y1,span.end.y)
		while y<end:
			var tall = 1 if f.slope!=0 else end-y
			var shift = lean(f,y)
			var left = span.position.x if a<=0 and px==0 else max(span.position.x,round(f.lo+(f.hi-f.lo)*a+shift))
			var right = span.end.x if b>=1 and px==0 else min(span.end.x,round(f.lo+(f.hi-f.lo)*b+shift))
			if px>0:
				right = min(span.end.x,round(f.lo+(f.hi-f.lo)*a+shift)+px)
			if right>left:
				out.append(Rect2(left,y,right-left,tall))
			y += tall
	return out

static func rows(spans):
	var out = {}
	for span in spans:
		for y in range(span.position.y,span.end.y):
			if not out.has(y):
				out[y] = []
			out[y].append([span.position.x,span.end.x])
	return out

static func by_start(a,b):
	return a[0]<b[0]

static func merge(list,sorter):
	list.sort_custom(sorter,"by_start")
	var out = []
	for item in list:
		if not out.empty() and item[0]<=out[-1][1]:
			out[-1][1] = max(out[-1][1],item[1])
		else:
			out.append([item[0],item[1]])
	return out

# Grow by whole pixels, continuing the slant past the top and bottom edges.
static func grow(source,n,slope,sorter,soft=false):
	if n<=0 or source.empty():
		return source
	var first = source.keys().min()
	var last = source.keys().max()
	var now = source
	for _step in range(n):
		var next = {}
		for y in range(first,last+1):
			var parts = []
			for item in now.get(y,[]):
				parts.append([item[0]-1,item[1]+1])
			for near in [y-1,y+1]:
				for item in now.get(near,[]):
					parts.append(item)
			if not parts.empty():
				next[y] = merge(parts,sorter)
		now = next
	for i in range(1,n+1):
		for edge in [[first,-i],[last,i]]:
			var shift = round(slope*edge[1])
			var parts = []
			for item in source[edge[0]]:
				# Around a rounded end the frame narrows with it.
				var pad = n
				var low = item[0]
				var high = item[1]
				for step in range(1,n+1):
					for near in source.get(edge[0]-step*int(sign(edge[1])),[]):
						if near[0]<=item[1] and near[1]>=item[0]:
							low = min(low,near[0])
							high = max(high,near[1])
				if soft and low<item[0] and high>item[1]:
					pad = n-i
				parts.append([item[0]+shift-pad,item[1]+shift+pad])
			# Where the shape steps in, wider rows further away still reach here.
			for step in range(1,n-i+1):
				var skip = round(slope*(edge[1]+step*int(sign(edge[1]))))
				for near in source.get(edge[0]-step*int(sign(edge[1])),[]):
					parts.append([near[0]+skip-(n-i-step),near[1]+skip+(n-i-step)])
			now[edge[0]+edge[1]] = merge(parts,sorter)
	return now

# Outline for slanted shapes. The slant carries on past the top and bottom, and
# steep sides count diagonal neighbours so the line never breaks at a corner.
static func outline(source,n,f,sorter):
	if n<=0 or source.empty():
		return source
	var first = source.keys().min()
	var last = source.keys().max()
	var now = {}
	for y in range(first-2*n,last+2*n+1):
		var from = clamp(y,first,last)
		var shift = round(f.slope*(y-from))
		now[y] = []
		for item in source.get(from,[]):
			now[y].append([item[0]+shift,item[1]+shift])
	var side = 1 if abs(f.slope)>0.6 else 0
	for _step in range(n):
		var next = {}
		for y in now:
			var parts = []
			for item in now[y]:
				parts.append([item[0]-1,item[1]+1])
			for near in [y-1,y+1]:
				for item in now.get(near,[]):
					parts.append([item[0]-side,item[1]+side])
			next[y] = merge(parts,sorter)
		now = next
	var out = {}
	for y in range(first-n,last+n+1):
		out[y] = now[y]
	return out

# The frame always reaches around everything inside it.
static func enclose(outer,inner,n,sorter):
	for y in inner:
		for step in range(-n,n+1):
			var parts = outer.get(y+step,[]).duplicate(true)
			for item in inner[y]:
				parts.append([item[0]-(n-abs(step)),item[1]+(n-abs(step))])
			outer[y+step] = merge(parts,sorter)
	return outer

static func rects(source):
	var out = []
	for y in source:
		for item in source[y]:
			out.append(Rect2(item[0],y,item[1]-item[0],1))
	return out

# Hollow outline, so a see-through background really shows the stage.
static func ring(outer,inner):
	var out = []
	for y in outer:
		for item in outer[y]:
			var x = item[0]
			for hole in inner.get(y,[]):
				if hole[1]<=x or hole[0]>=item[1]:
					continue
				if hole[0]>x:
					out.append(Rect2(x,y,hole[0]-x,1))
				x = max(x,hole[1])
			if x<item[1]:
				out.append(Rect2(x,y,item[1]-x,1))
	return out

# Whether the shape has a slant that the fill edge can follow.
static func leans(spans,w,h):
	var f = fit(spans,w,h,true)
	var middle = (f.lo+f.hi)/2.0
	for y in range(1,int(h)):
		if round(middle+lean(f,y))!=round(middle+lean(f,0)):
			return true
	return false

# The fill edge can stay straight, but the frame always follows the shape.
static func build(spans,w,h,follow,gap,border,sorter):
	var f = fit(spans,w,h,follow)
	var line = f if follow else fit(spans,w,h,true)
	var base = rows(spans)
	if abs(line.slope)>0.05:
		var hole = outline(base,gap,line,sorter)
		return {"fit":f,"back":rects(hole) if gap>0 else spans,"ring":ring(outline(base,gap+border,line,sorter),hole) if border>0 else []}
	var inner = grow(base,gap,line.slope,sorter,true)
	return {"fit":f,"back":rects(inner) if gap>0 else spans,"ring":ring(enclose(grow(base,gap+border,line.slope,sorter,true),inner,border,sorter) if gap>0 else grow(base,border,line.slope,sorter,true),inner) if border>0 else []}
