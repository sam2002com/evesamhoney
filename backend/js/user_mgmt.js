/* Presentation only for every menu page except the dashboard: page header, table search, row actions.
   Elements are moved, never recreated, so their links and handlers keep working. */
jQuery(function ($) {
	/* Clickable list rows, and the panels and tabs of the details pages (.fp). */
	$(document).on('click', 'tr.um-open', function (e) {
		if (!$(e.target).closest('a, button, form, input').length) { document.location = $(this).data('href'); }
	});
	$(document).on('click', '.fp button', function () {
		var b = $(this), root = b.closest('.fp');
		if (b.is('[data-fp-open]')) {
			root.find('.fp-panel').prop('hidden', true);
			var panel = $('#' + b.data('fp-open')).prop('hidden', false);
			panel.find('.form-control').first().trigger('focus');
			panel[0].scrollIntoView({ block: 'nearest', behavior: 'smooth' });
		} else if (b.is('[data-fp-close]')) {
			b.closest('.fp-panel').prop('hidden', true);
		} else if (b.is('[data-fp-tab]')) {
			root.find('[data-fp-tab]').removeClass('on');
			b.addClass('on');
			root.find('.fp-tab').prop('hidden', true);
			$('#fp-tab-' + b.data('fp-tab')).prop('hidden', false);
		}
	});

	/* Re-arranges a ticket's existing markup into the details layout. Buttons, links and forms are moved, so they keep working. */
	function complaintPage(wrap) {
		var key = String($('#main-content').data('page'));
		var box = wrap.find('.obj_details').first();
		if (!box.length) { return false; }
		var rows = {};
		box.find('.obj_container_row').each(function () {
			var label = $.trim($(this).children('.obj-col-1').text()).replace(/\s*:$/, '').toLowerCase();
			rows[label] = $(this).children('.obj-col-2');
		});
		var text = function (k) { return rows[k] ? $.trim(rows[k].text()) : ''; };
		var back = box.find('a').filter(function () { return $.trim($(this).text()) === 'Back'; }).first();
		var page = $('<div class="cp"></div>');
		if (back.length) { back.attr('class', 'fp-back').html('<i class="fa fa-arrow-left"></i> Back').appendTo(page); }

		var heading = $.trim(box.find('h1, h2').first().text()), cut = heading.indexOf(':');
		var hero = $('<div class="fp-card fp-hero"><div class="fp-cover"></div><div class="fp-id"><span class="fp-avatar"><i class="fa fa-comments"></i></span><div class="fp-name"><h1></h1><p></p></div><div class="fp-actions"></div></div></div>').appendTo(page);

		/* Forward, close, re-open and similar screens are a single form. */
		var form = box.find('form').first();
		if (!rows['ticket number']) {
			var task = $.trim(box.children('div').filter(function () { return !$(this).find('h1, h2, form, iframe, div').length && $.trim($(this).text()); }).first().text());
			hero.find('h1').text(task || (key.indexOf('details') > -1 ? 'Chat' : heading));
			hero.find('p').text(heading);
			if (form.length) { $('<div class="fp-card cp-form"></div>').append(form).appendTo(page); }
			else { $('<div class="fp-card cp-form"></div>').append(box.children().not(':has(h1, h2), hr')).appendTo(page); }
			box.replaceWith(page);
			return true;
		}

		var title = cut > -1 ? $.trim(heading.slice(cut + 1)) : heading;
		hero.find('h1').text(title || text('ticket number'));
		hero.find('p').text($.grep([text('ticket number'), text('report type'), text('report channel'), $.trim(text('dated') + ' ' + text('time'))], function (v) { return v; }).join('  ·  '));
		var status = text('status');
		if (status) { hero.find('h1').append(' ', $('<span class="fp-badge"></span>').toggleClass('fp-off', /closed|disregard/i.test(status)).text(status)); }

		box.find('.control_container button').each(function () {
			var b = $(this), danger = /disregard/i.test(b.text());
			b.removeAttr('style').removeClass('btn-primary').addClass(danger ? 'btn-default fp-danger' : (hero.find('.btn-primary').length ? 'btn-default' : 'btn-primary'));
			if (/pull/i.test(b.text())) { b.find('i').attr('class', 'fa fa-hand-grab-o'); }
			hero.find('.fp-actions').append(b);
		});

		var info = $('<div class="fp-card cp-info"><h3>Details</h3><dl></dl></div>').appendTo(page);
		$.each(rows, function (label, cell) {
			if (/^(ticket number|report type|report channel|dated|time|status|subject|action taken)$/.test(label) || (!$.trim(cell.text()) && !cell.find('img, a').length)) { return; }
			var item = $('<div></div>').toggleClass('cp-long', /^complaint|photos/.test(label));
			item.append($('<dt></dt>').text(label)).append($('<dd></dd>').append(cell.contents()));
			info.find('dl').append(item);
		});

		var trail = rows['action taken'] ? rows['action taken'].find('table').first() : $();
		if (trail.length) {
			trail.removeAttr('style').attr('class', 'fp-table');
			var card = $('<div class="fp-card"><div class="fp-tabs"><h3>Action history</h3></div></div>').appendTo(page);
			if (trail.find('tbody tr').length) { card.append($('<div class="fp-scroll"></div>').append(trail)); }
			else { card.append('<div class="fp-empty">No actions recorded yet.</div>'); }
		}
		box.replaceWith(page);
		return true;
	}

	var root = $('#main-content.um');
	if (!root.length) { return; }
	var pages = {
		'view-user': ['Users', 'Accounts that can sign in, and what each one may do', 'fa-users'],
		'add-user': ['Add user', 'Create a staff account and give it a role', 'fa-user-plus'],
		'view-rights': ['Rights', 'The permissions that roles and users can be given', 'fa-key'],
		'view-roles': ['Roles', 'Groups of rights shared by staff with the same job', 'fa-briefcase'],
		'add-role': ['Add role', 'Name the role and choose its rights', 'fa-briefcase'],
		'view-section': ['Sections', 'Departments and teams', 'fa-sitemap'],
		'add-section': ['Add section', 'Create a department or team', 'fa-sitemap'],
		'view-faq': ['FAQ', 'Questions and answers shown to app users', 'fa-question-circle'],
		'view-farmer': ['Farmers', 'Beekeepers and their contact details', 'fa-user'],
		'view-farm': ['Farms', 'Where the apiaries are located', 'fa-leaf'],
		'view-apiary': ['Apiaries', 'Groups of hives on each farm', 'fa-map-marker'],
		'view-beehive': ['Beehives', 'Every hive and its current stage', 'fa-cubes'],
		'view-harvest': ['Harvests', 'Honey and wax collected from hives', 'fa-balance-scale'],
		'honey-monitor': ['Lifecycle monitor', 'Where each hive is, and what is due next', 'fa-heartbeat'],
		'honey-lifecycle': ['Honey lifecycle', 'How long each hive stage should take', 'fa-refresh'],
		'honey-reports': ['Reports', 'Production totals, stages and top producers', 'fa-bar-chart'],
		'view-client-tourist': ['Field officers', 'People who record hives from the app', 'fa-briefcase'],
		'view-client-director': ['Directors', 'Accounts with director access', 'fa-star'],
		'view-client-staff': ['Staff', 'Staff app accounts', 'fa-users'],
		'add-client': ['App user', 'Create or update an app account', 'fa-user-plus'],
		'add-complaints': ['Add complaint', 'Record a complaint in three steps', 'fa-plus-circle'],
		'view-added-ticket': ['Ticket', 'The complaint you just recorded', 'fa-ticket'],
		'new-complaints': ['New complaints', 'Waiting to be picked up', 'fa-inbox'],
		'process-complaints': ['In progress', 'Complaints being worked on', 'fa-cogs'],
		'disregarded-complaints': ['Disregarded', 'Complaints set aside', 'fa-ban'],
		'pending-complaints': ['Pending', 'Complaints waiting on someone else', 'fa-clock-o'],
		'resolved-complaints': ['Resolved', 'Awaiting closure', 'fa-check-circle'],
		'closed-complaints': ['Closed', 'Finished complaints', 'fa-archive'],
		'all-complaints': ['All complaints', 'Every complaint at every stage', 'fa-list'],
		'view-company': ['Company', 'Companies and their branches', 'fa-building'],
		'add-company': ['Company', 'Company details', 'fa-building'],
		'view-branch': ['Branches', 'Branches of the company', 'fa-code-fork'],
		'add-branch': ['Branch', 'Branch details', 'fa-code-fork'],
		'view-payment-methods': ['Payment methods', 'How money is received', 'fa-credit-card'],
		'payment-method-details': ['Payment method', 'Provider settings', 'fa-credit-card'],
		'view-contacts': ['Contacts', 'Contact details shown to users', 'fa-phone'],
		'add-contacts': ['Contact', 'Contact details', 'fa-phone'],
		'my-account': ['My account', 'Change your password', 'fa-lock']
	};
	var wrap = root.find('.wrapper').first();
	if (!wrap.length) { return; }
	var key = String(root.data('page'));

	/* Complaint lists: the whole row opens the ticket. */
	wrap.find('table.table tbody tr').each(function () {
		var link = $(this).find('a[href*="-complaints-details"]').first();
		if (link.length) { $(this).addClass('um-open').attr('data-href', link.attr('href')); }
	});
	if (/-complaints-details$/.test(key) && complaintPage(wrap)) { return; }
	/* Anything not listed takes its title from the page's own heading. */
	var heading = $.trim(wrap.find('h2, h3').first().text()).toLowerCase() || key.replace(/-/g, ' ');
	var page = pages[key] || [heading.charAt(0).toUpperCase() + heading.slice(1), '', /complaint/.test(key) ? 'fa-comments' : 'fa-file-text-o'];
	if (pages[key] === undefined) { root.addClass('um-plain'); }
	if (key.indexOf('fa-phone') > -1) { page[2] = 'fa-phone'; }
	var head = $('<div class="um-head"><div class="um-title"><i class="fa ' + page[2] + '"></i><div><h1></h1><p></p></div></div><div class="um-actions"></div></div>');
	head.find('h1').text(page[0]);
	head.find('p').text(page[1]);
	wrap.prepend(head);
	if (wrap.find('.fp-hero').length) {
		wrap.find('button').filter(function () { return $.trim($(this).text()) === 'Back'; }).first().each(function () {
			var b = $(this), column = b.parent('[class*="col-"]');
			b.attr('class', 'fp-back').prepend('<i class="fa fa-arrow-left"></i> ').prependTo(wrap);
			if (!column.children().length) { column.remove(); }
		});
		head.remove();
	}

	/* A page may name its own screen and supply the header button. */
	wrap.find('.um-page-title').each(function () { head.find('h1').text($(this).data('title')); });
	wrap.find('.um-head-action').appendTo(head.find('.um-actions'));

	/* Spacer markup left over from the old layout. */
	wrap.find('br, p').filter(function () { var e = $(this); return !e.closest('form, table').length && !e.children().length && !$.trim(e.text()); }).hide();

	/* The "Add ..." button belongs in the page header. */
	wrap.find('button.btn').filter(function () { return /^\s*add\b(?!\s*entry)/i.test($(this).text()); }).first().each(function () {
		var b = $(this), form = b.closest('form'), column = b.parent('[class*="col-"]');
		if (form.length) {
			/* Keep it submitting its own form from outside it. */
			if (!form.attr('id')) { form.attr('id', 'um-add-form'); }
			b.attr('form', form.attr('id'));
		}
		b.prepend('<i class="fa fa-plus"></i> ').appendTo(head.find('.um-actions'));
		if (!column.children().length) { column.remove(); }
	});

	/* Edit screens: name the page after the task and put Back in the header. */
	wrap.find('h4').filter(function () { return /^\s*(edit|new|set|assign)\b/i.test($(this).text()) && !/set rights\s*$/i.test($(this).text()); }).first().each(function () {
		head.find('h1').text($.trim($(this).text()));
		$(this).hide();
	});
	wrap.find('button').not('.fp-back').filter(function () { return $.trim($(this).text()) === 'Back'; }).first().each(function () {
		var b = $(this), column = b.parent('[class*="col-"]');
		b.removeClass('btn-primary').addClass('btn-default').prepend('<i class="fa fa-arrow-left"></i> ').appendTo(head.find('.um-actions'));
		if (!column.children().length) { column.remove(); }
	});

	/* Permission checkboxes become a grid of tiles with a select-all per group. */
	wrap.find('form.cmxform .form-group').filter(function () { return $(this).children('.form-group').find('input[type=checkbox]').length > 0; }).each(function () {
		var group = $(this).removeAttr('style').addClass('um-perms um-wide');
		group.children('.form-group').each(function () {
			var box = $(this).find('input[type=checkbox]').first();
			$(this).addClass('um-perm').find('label').attr('for', box.attr('id'));
		});
		var title = group.prev('.form-group');
		if (!title.length || title.find('input').length) { return; }
		title.addClass('um-group um-wide');
		var all = $('<button type="button" class="um-all">Select all</button>').appendTo(title);
		var boxes = group.find('input[type=checkbox]');
		var sync = function () { all.text(boxes.filter(':not(:checked)').length ? 'Select all' : 'Clear all'); };
		all.on('click', function () {
			var on = boxes.filter(':not(:checked)').length > 0;
			boxes.not(':disabled').prop('checked', on).trigger('change');
		});
		boxes.on('change', sync);
		sync();
	});

	/* "De-activate" sat beside "Deactivate"; the first only suspends sign-in. */
	wrap.find('td button').filter(function () { return $.trim($(this).text()) === 'De-activate'; }).text('Suspend');
	/* Long fields take the full row. */
	wrap.find('form.cmxform .form-group').each(function () {
		var g = $(this);
		if (g.find('textarea, button, table, input[type=submit]').length || g.find('input[type=checkbox]').length > 1) { g.addClass('um-wide'); }
	});

	wrap.find('table.table').each(function () {
		var table = $(this), rows = table.find('tbody > tr');
		if (table.closest('form.cmxform').length || table.hasClass('table_footer')) { return; }
		/* Settings grids you type into are not lists to filter. */
		if (table.find('input[type=text], input[type=number], input:not([type]), select').length) { table.addClass('um-grid').wrap('<div class="um-scroll um-alone"></div>'); return; }
		var headers = table.find('thead th').map(function () { return $.trim($(this).text()).toLowerCase(); }).get();
		var actionAt = headers.indexOf('action'), nameAt = headers.indexOf('names');
		rows.each(function () {
			var cells = $(this).children('td');
			if (actionAt > -1 && cells.eq(actionAt).find('a, button').length) {
				var cell = cells.eq(actionAt).addClass('um-acts');
				/* Drop the "|" separators, wherever the template put them. */
				cell.find('*').addBack().contents().filter(function () { return this.nodeType === 3 && /^[\s| ]+$/.test(this.nodeValue) && this.nodeValue.indexOf('|') > -1; }).remove();
				cell.find('a, button').each(function () {
					var el = $(this), icon = el.find('.fa-remove, .fa-times, .fa-trash').length;
					if (icon || /delete|deactivate|de-activate|remove/i.test(el.text())) { el.addClass('um-danger'); }
					if (!$.trim(el.text())) {
						var name = icon ? 'Delete' : (el.find('.fa-edit, .fa-pencil').length ? 'Edit' : '');
						if (name) { el.attr({ title: name, 'aria-label': name }); }
					}
				});
			}
			if (nameAt > -1) {
				var td = cells.eq(nameAt), name = $.trim(td.text());
				if (name) {
					var initials = $.map(name.split(/\s+/).slice(0, 2), function (w) { return w.charAt(0).toUpperCase(); }).join('');
					td.contents().wrapAll('<div class="um-person"><span></span></div>');
					td.find('.um-person').prepend($('<span class="um-avatar"></span>').text(initials));
				}
			}
		});

		var tools = $('<div class="um-tools"><div class="um-search"><i class="fa fa-search"></i><input type="search" placeholder="Filter this list" aria-label="Filter this list"></div><span class="um-count"></span></div>');
		var box = $('<div class="um-scroll"></div>');
		var none = $('<div class="um-none">No matching rows.</div>').hide();
		table.before(tools).before(box);
		box.append(table).append(none);
		table.closest('.panel-body').addClass('um-list');
		var count = function (n) { tools.find('.um-count').text(n + (n === 1 ? ' record' : ' records')); };
		count(rows.length);
		tools.find('input').on('input', function () {
			var q = $.trim(this.value).toLowerCase(), shown = 0;
			rows.each(function () {
				var hit = $(this).text().toLowerCase().indexOf(q) > -1;
				$(this).toggle(hit);
				if (hit) { shown++; }
			});
			none.toggle(shown === 0 && rows.length > 0);
			count(shown);
		}).on('keydown', function (e) { if (e.which === 13) { e.preventDefault(); } });
	});

	/* Reports: the one-row totals table reads better as tiles. */
	if (key === 'honey-reports') {
		var totals = wrap.find('table.table').first(), names = totals.find('th'), values = totals.find('tr').has('td').first().children('td');
		if (names.length && names.length === values.length) {
			var tiles = $('<div class="um-stats"></div>');
			names.each(function (i) { tiles.append($('<div class="um-stat"></div>').append($('<b></b>').text($.trim(values.eq(i).text()))).append($('<span></span>').text($.trim($(this).text())))); });
			var box = totals.closest('.um-scroll');
			box.prev('.um-tools').remove();
			box.replaceWith(tiles);
		}
		/* Short report tables need no filter box. */
		wrap.find('.um-tools').remove();
		wrap.find('.um-scroll').addClass('um-alone');
	}
	/* Hive status as a chip. */
	wrap.find('.um-scroll td').each(function () {
		var t = $.trim($(this).text());
		if (!$(this).children().length || !$(this).find('a, button, input').length) {
			if (/^\d+\s*d(ays?)? left$/i.test(t)) { $(this).html($('<span class="um-chip"></span>').text(t)); }
			else if (/overdue/i.test(t) && t.length < 30) { $(this).html($('<span class="um-chip um-bad"></span>').text(t)); }
		}
	});

	/* The old "Title (5)" headings above lists repeat the new header and count. */
	wrap.find('h4').filter(function () { return /^\s*(user|users|set rights|\d+\s+entries|[a-z ]+\(\d+\))\s*$/i.test($(this).text()); }).hide();
});
