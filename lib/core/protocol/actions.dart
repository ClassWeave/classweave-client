/// All action string constants matching Host's CommandDispatcher.
class Actions {
  Actions._();

  // System domain
  static const sessionHello = 'session.hello';
  static const sessionWelcome = 'session.welcome';
  static const heartbeatPing = 'heartbeat.ping';
  static const heartbeatPong = 'heartbeat.pong';
  static const syncRequest = 'sync.request';
  static const presenceUpdate = 'presence.update';

  // Scene domain
  static const setMode = 'setMode';
  static const modeChanged = 'modeChanged';

  // Deck domain
  static const next = 'next';
  static const prev = 'prev';
  static const goto = 'goto';
  static const danmakuSend = 'danmaku.send';
  static const danmakuToggle = 'danmaku.toggle';
  static const danmakuClear = 'danmaku.clear';
  static const metaUpdate = 'meta.update';
  static const slideChanged = 'slideChanged';
  static const metaUpdated = 'metaUpdated';
  static const danmakuToggled = 'danmakuToggled';
  static const danmakuCleared = 'danmakuCleared';

  // Whiteboard domain
  static const strokeBegin = 'stroke.begin';
  static const strokeAppend = 'stroke.append';
  static const strokeEnd = 'stroke.end';
  static const strokeCommitted = 'strokeCommitted';
  static const textCreate = 'text.create';
  static const textUpdate = 'text.update';
  static const textCreated = 'textCreated';
  static const textUpdated = 'textUpdated';
  static const noteCreate = 'note.create';
  static const noteUpdate = 'note.update';
  static const noteCreated = 'noteCreated';
  static const noteUpdated = 'noteUpdated';
  static const shapeCreate = 'shape.create';
  static const shapeUpdate = 'shape.update';
  static const shapeCreated = 'shapeCreated';
  static const shapeUpdated = 'shapeUpdated';
  static const eraseApply = 'erase.apply';
  static const elementErased = 'elementErased';
  static const elementDelete = 'element.delete';
  static const elementDeleted = 'elementDeleted';
  static const clear = 'clear';
  static const cleared = 'cleared';
  static const pageSet = 'page.set';
  static const pageChanged = 'pageChanged';
}
